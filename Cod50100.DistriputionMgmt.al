codeunit 50100 "Consumption Distribution Mgt."
{
    [EventSubscriber(ObjectType::Table, Database::"Production Order", 'OnAfterValidateEvent', 'Source No.', true, true)]
    local procedure ProdOrder_OnAfterValidateSourceNo(var Rec: Record "Production Order"; var xRec: Record "Production Order"; CurrFieldNo: Integer)
    var
        Family: Record Family;
    begin
        if Rec."Source Type" = "Prod. Order Source Type"::Family then begin
            Family.Reset();
            if Family.Get(Rec."Source No.") then
                if Family."Distribution Consumption" = true then begin
                    Rec."Distribution Consumption" := true;
                    Rec.Modify();
                end;
        end;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Item Journal Line", 'OnBeforePostingItemJnlFromProduction', '', false, false)]
    local procedure SkipDistributionConsumptionFromProd(var ItemJournalLine: Record "Item Journal Line"; Print: Boolean; var IsHandled: Boolean)
    var
        Msg: TextBuilder;
    begin
        ItemJournalLine.SetRange("Distribution Consumption", false);
    end;

    procedure DistributeLine(var JnlLine: Record "Item Journal Line"): Integer
    var
        ProdOrder: Record "Production Order";
        OutputDict: Dictionary of [Integer, Decimal];   // O[i]
        ConsDict: Dictionary of [Integer, Decimal];     // A[i]
        RatioDict: Dictionary of [Integer, Decimal];    // R[i]
        TargetDict: Dictionary of [Integer, Decimal];   // T[i]
        DeficitDict: Dictionary of [Integer, Decimal];  // D[i]
        AllocDict: Dictionary of [Integer, Decimal];    // a[i]
        WeightDict: Dictionary of [Integer, Decimal];   // W[i] = O[i] * PerUnit[i]
        Lines: List of [Integer];
        TotalOutput: Decimal;
        TotalCons: Decimal;
        NewQtyAbs: Decimal;
        SumDeficit: Decimal;
        UOMPrec: Decimal;
        LineNo: Integer;
        TotalWeight: Decimal;
        i: Integer;
        r, t, d, rest : Decimal;
        Created: Integer;
        AdditiveQty: Decimal; //NEW

    begin
        // Grundprüfungen
        JnlLine.TestField("Entry Type", JnlLine."Entry Type"::Consumption);
        JnlLine.TestField("Order No.");
        JnlLine.TestField("Order Line No.");
        JnlLine.TestField("Item No.");

        // Zulässige Verteilung?
        ProdOrder.Reset();
        if ProdOrder.Get("Production Order Status"::Released, JnlLine."Order No.") then
            if ProdOrder."Distribution Consumption" = false then
                exit(0);

        //Neue Komponente auf andere FA - Zeilen replizieren
        EnsureComponentReplicatedForOrder(JnlLine);

        // O[i] und A[i] laden
        LoadOAFromLedger(JnlLine, OutputDict, ConsDict, Lines, TotalOutput, TotalCons);
        NewQtyAbs := Abs(JnlLine.Quantity);

        if TotalOutput = 0 then begin
            AllocDict.Add(JnlLine."Order Line No.", NewQtyAbs);
            Created := CreateSplitLinesToStaging(JnlLine, AllocDict);
            MarkOriginalAsDistributed(JnlLine);
            exit(Created);
        end;

        // --- Per-Unit-Bedarf je Zeile + Gewicht W[i] aufbauen ---
        TotalWeight := 0;
        for i := 1 to Lines.Count() do begin
            LineNo := Lines.Get(i);
            // PerUnit[i] = erwartete Komponentmenge pro 1 Stück Output auf dieser FA-Zeile
            r := GetPerUnitCompRequirement(JnlLine."Order No.", LineNo, JnlLine."Item No.", JnlLine."Variant Code");

            // W[i] = O[i] * PerUnit[i]
            t := OutputDict.Get(LineNo) * r; // W[i]
            WeightDict.Set(LineNo, t);
            TotalWeight += t;
        end;

        // --- R[i], T[i], D[i] mit W[i] statt O[i] berechnen ---
        SumDeficit := 0;
        for i := 1 to Lines.Count() do begin
            LineNo := Lines.Get(i);

            if TotalWeight > 0 then
                r := WeightDict.Get(LineNo) / TotalWeight
            else
                // Fallback: wenn alle PerUnit=0 waren, verteile nach O[i]
                r := OutputDict.Get(LineNo) / TotalOutput;

            RatioDict.Set(LineNo, r);

            t := r * (TotalCons + NewQtyAbs);      // Zielverbrauch nach der Buchung
            TargetDict.Set(LineNo, t);

            //NEW Block
            AdditiveQty := GetAdditiveQtyForLine(JnlLine."Order No.", LineNo, JnlLine."Item No."); // Additivmengen werden als bereits verbrauchte Menge betrachtet
            d := Max(0, t - (ConsDict.Get(LineNo) + AdditiveQty)); // Defizit vor der Buchung
            DeficitDict.Set(LineNo, d);

            SumDeficit += d;
        end;


        // Verteilung a[i]
        if SumDeficit >= NewQtyAbs then begin
            for i := 1 to Lines.Count() do begin
                LineNo := Lines.Get(i);
                if SumDeficit <> 0 then
                    AllocDict.Set(LineNo, NewQtyAbs * DeficitDict.Get(LineNo) / SumDeficit)
                else
                    AllocDict.Set(LineNo, 0);
            end;
        end else begin
            for i := 1 to Lines.Count() do begin
                LineNo := Lines.Get(i);
                AllocDict.Set(LineNo, DeficitDict.Get(LineNo));
            end;
            rest := NewQtyAbs - SumDict(AllocDict, Lines);
            if rest > 0 then
                for i := 1 to Lines.Count() do begin
                    LineNo := Lines.Get(i);
                    AllocDict.Set(LineNo, AllocDict.Get(LineNo) + RatioDict.Get(LineNo) * rest);
                end;
        end;

        // Rundung & Restkorrektur
        UOMPrec := GetQtyRoundingPrecision(JnlLine."Item No.", JnlLine."Unit of Measure Code");
        //if UOMPrec = 0 then UOMPrec := 0.00001;
        RoundAllocToUOM(AllocDict, Lines, UOMPrec);
        FixRoundingRemainder(AllocDict, Lines, NewQtyAbs, TargetDict, ConsDict, UOMPrec);

        // nur ERZEUGEN, Original sperren
        Created := CreateSplitLinesToStaging(JnlLine, AllocDict);
        MarkOriginalAsDistributed(JnlLine);

        exit(Created);
    end;

    // ===== Daten laden =====
    local procedure LoadOAFromLedger(
        JnlLine: Record "Item Journal Line";
        var OutputDict: Dictionary of [Integer, Decimal];
        var ConsDict: Dictionary of [Integer, Decimal];
        var Lines: List of [Integer];
        var TotalOutput: Decimal;
        var TotalCons: Decimal)
    var
        LineNo: Integer;
        Oi: Decimal;
        Ai: Decimal;
        i: Integer;
    begin
        Lines := GetFamilyLines(JnlLine."Order No.");
        TotalOutput := 0;
        TotalCons := 0;

        for i := 1 to Lines.Count() do begin
            LineNo := Lines.Get(i);
            Oi := GetGoodOutputQty(JnlLine."Order No.", LineNo);
            Ai := GetConsumedQtyForComponent(JnlLine."Order No.", LineNo, JnlLine."Item No.", JnlLine."Variant Code");
            OutputDict.Set(LineNo, Oi);
            ConsDict.Set(LineNo, Ai);
            TotalOutput += Oi;
            TotalCons += Ai;
        end;
    end;

    local procedure GetFamilyLines(OrderNo: Code[20]): List of [Integer]
    var
        POL: Record "Prod. Order Line";
        Lines: List of [Integer];
    begin
        POL.Reset();
        POL.SetRange(Status, "Production Order Status"::Released);
        POL.SetRange("Prod. Order No.", OrderNo);
        if POL.FindSet() then
            repeat
                Lines.Add(POL."Line No.");
            until POL.Next() = 0;
        exit(Lines);
    end;

    local procedure GetGoodOutputQty(OrderNo: Code[20]; OrderLineNo: Integer): Decimal
    var
        ILE: Record "Item Ledger Entry";
        Qty: Decimal;
    begin
        Qty := 0;
        ILE.Reset();
        ILE.SetRange("Entry Type", "Item Ledger Entry Type"::Output);
        ILE.SetRange("Order No.", OrderNo);
        ILE.SetRange("Order Line No.", OrderLineNo);
        if ILE.FindSet() then
            repeat
                Qty += ILE.Quantity;
            until ILE.Next() = 0;
        exit(Qty);
    end;

    local procedure GetConsumedQtyForComponent(OrderNo: Code[20]; OrderLineNo: Integer; ItemNo: Code[20]; VariantCode: Code[10]): Decimal
    var
        ILE: Record "Item Ledger Entry";
        Qty: Decimal;
    begin
        Qty := 0;
        ILE.Reset();
        ILE.SetRange("Entry Type", "Item Ledger Entry Type"::Consumption);
        ILE.SetRange("Order No.", OrderNo);
        ILE.SetRange("Order Line No.", OrderLineNo);
        ILE.SetRange("Item No.", ItemNo);
        if VariantCode <> '' then
            ILE.SetRange("Variant Code", VariantCode);
        if ILE.FindSet() then
            repeat
                Qty += -ILE.Quantity; // Consumption negativ -> als positives A[i]
            until ILE.Next() = 0;
        exit(Qty);
    end;

    // ===== Rundung / Rest =====
    local procedure RoundAllocToUOM(var Alloc: Dictionary of [Integer, Decimal]; Lines: List of [Integer]; UOMPrec: Decimal)
    var
        i: Integer;
        ln: Integer;
    begin
        for i := 1 to Lines.Count() do begin
            ln := Lines.Get(i);
            Alloc.Set(ln, Round(Alloc.Get(ln), UOMPrec, '='));
        end;
    end;

    local procedure FixRoundingRemainder(
        var Alloc: Dictionary of [Integer, Decimal];
        Lines: List of [Integer];
        Total: Decimal;
        TDict: Dictionary of [Integer, Decimal];
        ConsDict: Dictionary of [Integer, Decimal];
        UOMPrec: Decimal)
    var
        rest: Decimal;
        bestLine: Integer;
        i: Integer;
        ln: Integer;
        bestDelta: Decimal;
        delta: Decimal;
        hasBest: Boolean;
    begin
        rest := Total - SumDict(Alloc, Lines);

        while Abs(rest) >= UOMPrec do begin
            hasBest := false;
            bestLine := 0;

            for i := 1 to Lines.Count() do begin
                ln := Lines.Get(i);
                delta := TDict.Get(ln) - (ConsDict.Get(ln) + Alloc.Get(ln));

                if not hasBest then begin
                    bestDelta := delta;
                    bestLine := ln;
                    hasBest := true;
                end else begin
                    if (rest > 0) and (delta > bestDelta) then begin
                        bestDelta := delta;
                        bestLine := ln;
                    end else
                        if (rest < 0) and (delta < bestDelta) then begin
                            bestDelta := delta;
                            bestLine := ln;
                        end;
                end;
            end;

            if (not hasBest) or (bestLine = 0) then
                exit;

            if rest > 0 then
                Alloc.Set(bestLine, Alloc.Get(bestLine) + UOMPrec)
            else
                Alloc.Set(bestLine, Max(0, Alloc.Get(bestLine) - UOMPrec));

            rest := Total - SumDict(Alloc, Lines);
        end;
    end;

    // ===== NUR ERZEUGEN: Ziel-Buchblatt =====
    local procedure CreateSplitLinesToStaging(var Orig: Record "Item Journal Line"; Alloc: Dictionary of [Integer, Decimal]): Integer
    var
        NewLine: Record "Item Journal Line";
        Lines: List of [Integer];
        i: Integer;
        LineNo: Integer;
        QtyShare: Decimal;
        NextNo: Integer;
        Created: Integer;
        TrackAvail: Dictionary of [Text, Decimal]; // Key = Lot|Package|Serial, Value = verbleibend (Base)
        CompLineNo: Integer;
    begin
        Lines := Alloc.Keys();

        BuildTrackingAvailability(TrackAvail, Orig);

        NextNo := GetNextLineNo(Orig."Journal Template Name", Orig."Journal Batch Name");

        for i := 1 to Lines.Count() do begin
            LineNo := Lines.Get(i);
            QtyShare := Alloc.Get(LineNo);
            if QtyShare = 0 then
                continue;

            NewLine.Init();
            NewLine.Validate("Journal Template Name", Orig."Journal Template Name");
            NewLine.Validate("Journal Batch Name", Orig."Journal Batch Name");
            NewLine."Line No." := NextNo;
            NextNo += 10000;

            NewLine.Validate("Entry Type", Orig."Entry Type");
            // Prod.-Bezug
            NewLine.Validate("Order No.", Orig."Order No.");
            NewLine.Validate("Order Line No.", LineNo);

            if FindProdOrderCompLine(Orig, LineNo, CompLineNo) then
                NewLine.Validate("Prod. Order Comp. Line No.", CompLineNo)
            else
                NewLine.Validate("Prod. Order Comp. Line No.", Orig."Prod. Order Comp. Line No.");

            // Kopfdaten
            NewLine.Validate("Posting Date", Orig."Posting Date");
            NewLine.Validate("Document No.", Orig."Document No.");
            NewLine."External Document No." := Orig."External Document No.";

            NewLine.Validate("Variant Code", Orig."Variant Code");
            NewLine.Validate("Location Code", Orig."Location Code");
            NewLine.Validate("Bin Code", Orig."Bin Code");

            NewLine.Validate("Reason Code", Orig."Reason Code");

            // Menge mit Vorzeichen der Originalzeile
            NewLine.Validate(Quantity, Orig.Quantity / Abs(Orig.Quantity) * QtyShare);

            // neue Zeile selbst NICHT sperren
            NewLine."Distribution Consumption" := false;

            NewLine.Insert(true);
            Created += 1;

            CopyTrackingFromOriginToNewLine(Orig, NewLine, Abs(NewLine.Quantity), TrackAvail);
        end;

        exit(Created);
    end;

    local procedure MarkOriginalAsDistributed(var Orig: Record "Item Journal Line")
    begin
        if not Orig."Distribution Consumption" then begin
            Orig."Distribution Consumption" := true;
            Orig.Modify();
        end;
    end;

    // ===== Utilities =====
    local procedure GetQtyRoundingPrecision(ItemNo: Code[20]; UOMCode: Code[10]): Decimal
    var
        Item: Record "Item";
    begin
        if Item.Get(ItemNo) then
            exit(Item."Rounding Precision");
    end;

    local procedure SumDict(Alloc: Dictionary of [Integer, Decimal]; Lines: List of [Integer]): Decimal
    var
        i: Integer;
        ln: Integer;
        sum: Decimal;
    begin
        sum := 0;
        for i := 1 to Lines.Count() do begin
            ln := Lines.Get(i);
            if Alloc.ContainsKey(ln) then
                sum += Alloc.Get(ln);
        end;
        exit(sum);
    end;

    local procedure GetNextLineNo(Template: Code[10]; Batch: Code[10]): Integer
    var
        IJL: Record "Item Journal Line";
    begin
        IJL.Reset();
        IJL.SetRange("Journal Template Name", Template);
        IJL.SetRange("Journal Batch Name", Batch);
        if IJL.FindLast() then
            exit(IJL."Line No." + 10000);
        exit(10000);
    end;

    local procedure Max(a: Decimal; b: Decimal): Decimal
    begin
        if a > b then
            exit(a);
        exit(b);
    end;

    local procedure GetPerUnitCompRequirement(OrderNo: Code[20]; OrderLineNo: Integer; CompItemNo: Code[20]; CompVariant: Code[10]): Decimal
    var
        POL: Record "Prod. Order Line";
        POC: Record "Prod. Order Component";
        POCRef: Record "Prod. Order Component";
        ExpQty: Decimal;
        PlannedOutQty: Decimal;
    begin
        // Geplante Ausbringung der FA-Zeile
        POL.Reset();
        POL.SetRange(Status, POL.Status::Released);
        POL.SetRange("Prod. Order No.", OrderNo);
        POL.SetRange("Line No.", OrderLineNo);
        if not POL.FindFirst() then
            exit(0);

        PlannedOutQty := POL.Quantity;
        if PlannedOutQty = 0 then
            exit(0);

        // Erwartete Menge der KONKRETEN Komponente summieren (mehrere POC-Zeilen möglich)
        POC.Reset();
        POC.SetRange(Status, POL.Status);
        POC.SetRange("Prod. Order No.", OrderNo);
        POC.SetRange("Prod. Order Line No.", OrderLineNo);
        POC.SetRange("Item No.", CompItemNo);
        if CompVariant <> '' then
            POC.SetRange("Variant Code", CompVariant);

        if POC.FindSet() then
            repeat
                if (POC.Quantity = 0) AND (POC."Dist. Ref. Line No." <> 0) then begin
                    if POCRef.Get(POC.Status, POC."Prod. Order No.", POC."Prod. Order Line No.", POC."Dist. Ref. Line No.") then begin
                        ExpQty += POCRef."Expected Quantity";
                    end else
                        exit(0);
                end else
                    ExpQty += POC."Expected Quantity";
            until POC.Next() = 0;

        exit(ExpQty / PlannedOutQty);
    end;

    local procedure CopyTrackingFromOriginToNewLine(var Orig: Record "Item Journal Line"; var NewLine: Record "Item Journal Line"; QtyShareAbs: Decimal; var TrackAvail: Dictionary of [Text, Decimal])
    var
        ResFrom: Record "Reservation Entry";
        ResTo: Record "Reservation Entry";
        QtyBaseToAssign: Decimal;
        MoveBase: Decimal;
        keyText: Text;
        RemBase: Decimal;
    begin
        if QtyShareAbs <= 0 then
            exit;

        // Zielbedarf in BASE umrechnen (wichtig!)
        //QtyBaseToAssign := ToBaseQty(NewLine."Item No.", NewLine."Unit of Measure Code", QtyShareAbs);
        QtyBaseToAssign := QtyShareAbs;

        // Origin-Reservierungen durchgehen – echte Zuteilung kommt aus TrackAvail
        GetReservEntriesForIJL(ResFrom, Orig);

        if ResFrom.FindSet(true) then
            repeat
                if QtyBaseToAssign <= 0 then
                    break;

                keyText := MakeTrackKey(ResFrom);
                if (not TrackAvail.ContainsKey(keyText)) then
                    continue;

                RemBase := TrackAvail.Get(keyText);
                if RemBase <= 0 then
                    continue;

                // Nimm nur, was sowohl benötigt als auch noch verfügbar ist
                MoveBase := QtyBaseToAssign;
                if MoveBase > RemBase then
                    MoveBase := RemBase;

                ResTo.TransferFields(ResFrom);
                SetReservEntrySourceToIJL(ResTo, NewLine);
                ResTo."Entry No." := 0;
                // Menge (Base) mit korrektem Demand-Vorzeichen für Consumption
                ResTo.Validate("Quantity (Base)", QtySign(NewLine) * MoveBase);
                ResTo.Insert();

                // Globale Restmenge für dieses (Charge|Paket|Serie) runterzählen
                TrackAvail.Set(keyText, RemBase - MoveBase);
                QtyBaseToAssign -= MoveBase;
            until ResFrom.Next() = 0;
    end;

    local procedure BuildTrackingAvailability(var TrackAvail: Dictionary of [Text, Decimal]; IJL: Record "Item Journal Line")
    var
        Res: Record "Reservation Entry";
        keyText: Text;
        qty: Decimal;
    begin
        //TrackAvail.Clear();
        GetReservEntriesForIJL(Res, IJL);
        if Res.FindSet(true) then
            repeat
                keyText := MakeTrackKey(Res);
                qty := Abs(Res."Quantity (Base)");
                if TrackAvail.ContainsKey(keyText) then
                    TrackAvail.Set(keyText, TrackAvail.Get(keyText) + qty)
                else
                    TrackAvail.Add(keyText, qty);
            until Res.Next() = 0;
    end;

    local procedure MakeTrackKey(Res: Record "Reservation Entry"): Text
    begin
        // Kombiniert Charge + Paket + Serie (Leersetzungen sind ok)
        exit(Format(Res."Lot No.") + '|' + Format(Res."Package No.") + '|' + Format(Res."Serial No."));
    end;

    local procedure GetReservEntriesForIJL(var Res: Record "Reservation Entry"; IJL: Record "Item Journal Line")
    begin
        Res.Reset();
        Res.SetRange("Item No.", IJL."Item No.");
        if IJL."Variant Code" <> '' then
            Res.SetRange("Variant Code", IJL."Variant Code");
        Res.SetRange("Location Code", IJL."Location Code");

        Res.SetRange("Source Type", Database::"Item Journal Line");
        Res.SetRange("Source Subtype", 5);
        Res.SetRange("Source ID", IJL."Journal Template Name");
        Res.SetRange("Source Batch Name", IJL."Journal Batch Name");
        Res.SetRange("Source Ref. No.", IJL."Line No.");
    end;

    local procedure SetReservEntrySourceToIJL(var Res: Record "Reservation Entry"; IJL: Record "Item Journal Line")
    begin
        Res."Source ID" := IJL."Journal Template Name";
        Res."Source Batch Name" := IJL."Journal Batch Name";
        Res."Source Ref. No." := IJL."Line No.";
    end;

    //Verbrauch daher ist die Menge im Reservierungsposten umgekehrt
    local procedure QtySign(IJL: Record "Item Journal Line"): Integer
    begin
        if IJL.Quantity > 0 then
            exit(-1);
        exit(1);
    end;

    local procedure EnsureComponentReplicatedForOrder(JnlLine: Record "Item Journal Line")
    var
        POL: Record "Prod. Order Line";
        SrcPOC: Record "Prod. Order Component";
        NewPOC: Record "Prod. Order Component";
        ExistsPOC: Record "Prod. Order Component";
    begin
        // Quelle (erste Zeile mit dieser Komponente)
        SrcPOC.Reset();
        SrcPOC.SetRange(Status, SrcPOC.Status::Released);
        SrcPOC.SetRange("Prod. Order No.", JnlLine."Order No.");
        SrcPOC.SetRange("Prod. Order Line No.", JnlLine."Order Line No.");
        SrcPOC.SetRange("Item No.", JnlLine."Item No.");
        SrcPOC.SetFilter("Dist. Ref. Line No.", '<>%1', 0);
        SrcPOC.SetRange("Additive", false); //NEW
        if JnlLine."Variant Code" <> '' then
            SrcPOC.SetRange("Variant Code", JnlLine."Variant Code");

        if not SrcPOC.FindFirst() then
            exit;

        // Für alle anderen FA-Zeilen replizieren
        POL.Reset();
        POL.SetRange(Status, POL.Status::Released);
        POL.SetRange("Prod. Order No.", JnlLine."Order No.");
        if POL.FindSet() then
            repeat
                ExistsPOC.Reset();
                ExistsPOC.SetRange(Status, POL.Status);
                ExistsPOC.SetRange("Prod. Order No.", POL."Prod. Order No.");
                ExistsPOC.SetRange("Prod. Order Line No.", POL."Line No.");
                ExistsPOC.SetRange("Item No.", SrcPOC."Item No.");
                ExistsPOC.SetFilter("Dist. Ref. Line No.", '<>%1', 0);
                if SrcPOC."Variant Code" <> '' then
                    ExistsPOC.SetRange("Variant Code", SrcPOC."Variant Code");

                if not ExistsPOC.FindFirst() then begin
                    NewPOC.Init();
                    NewPOC.TransferFields(SrcPOC);
                    NewPOC.Status := POL.Status;
                    NewPOC."Prod. Order No." := POL."Prod. Order No.";
                    NewPOC."Prod. Order Line No." := POL."Line No.";
                    NewPOC.InitNewLine(NewPOC);
                    NewPOC."Line No." += 10000;
                    CheckDistRefLineNo(SrcPOC, NewPOC);
                    NewPOC.Insert();
                end;
            until POL.Next() = 0;
    end;

    local procedure FindProdOrderCompLine(var JnlLine: Record "Item Journal Line"; LineNo: Integer; var CompLineNo: Integer): Boolean
    var
        ProdOrderComp: Record "Prod. Order Component";
    begin
        ProdOrderComp.Reset();
        ProdOrderComp.SetRange(Status, "Production Order Status"::Released);
        ProdOrderComp.SetRange("Prod. Order No.", JnlLine."Order No.");
        ProdOrderComp.SetRange("Prod. Order Line No.", LineNo);
        ProdOrderComp.SetRange("Item No.", JnlLine."Item No.");
        ProdOrderComp.SetRange("Variant Code", JnlLine."Variant Code");
        if ProdOrderComp.FindLast() then begin
            CompLineNo := ProdOrderComp."Line No.";
            exit(true);
        end;
        exit(false);
    end;

    local procedure CheckDistRefLineNo(SrcPOC: Record "Prod. Order Component"; var NewPOC: Record "Prod. Order Component")
    var
        RefOrderCompSrc: Record "Prod. Order Component";
        RefOrderCompNew: Record "Prod. Order Component";
    begin
        RefOrderCompSrc.Reset();
        if RefOrderCompSrc.Get(SrcPOC.Status, SrcPOC."Prod. Order No.", SrcPOC."Prod. Order Line No.", SrcPOC."Dist. Ref. Line No.") then begin
            RefOrderCompNew.Reset();
            RefOrderCompNew.SetRange(Status, NewPOC.Status);
            RefOrderCompNew.SetRange("Prod. Order No.", NewPOC."Prod. Order No.");
            RefOrderCompNew.SetRange("Prod. Order Line No.", NewPOC."Prod. Order Line No.");
            RefOrderCompNew.SetRange("Item No.", RefOrderCompSrc."Item No.");
            if RefOrderCompNew.FindFirst() then
                NewPOC."Dist. Ref. Line No." := RefOrderCompNew."Line No.";
        end;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Item Journal Line", 'OnAfterValidateEvent', 'Prod. Order Comp. Line No.', false, false)] //NEW
    local procedure SetAdditiveFlag(var Rec: Record "Item Journal Line"; var xRec: Record "Item Journal Line"; CurrFieldNo: Integer)
    var
        POC: Record "Prod. Order Component";
    begin
        if Rec."Order No." = '' then
            exit;
        if POC.Get(POC.Status::Released, Rec."Order No.", Rec."Order Line No.", Rec."Prod. Order Comp. Line No.") then
            if POC."Additive" then
                Rec."Additive" := true;
    end;

    local procedure GetAdditiveQtyForLine(OrderNo: Code[20]; OrderLineNo: Integer; DummyItemNo: Code[20]): Decimal //NEW
    var
        POC: Record "Prod. Order Component";
        ILE: Record "Item Ledger Entry";
        Qty: Decimal;
        DummyLineNo: Integer;
    begin
        Qty := 0;
        DummyLineNo := GetDummyCompLineNo(OrderNo, OrderLineNo, DummyItemNo);
        if DummyLineNo = 0 then
            exit(0);

        // NUR Additive, die GENAU auf diesen Dummy verweisen
        POC.SetRange(Status, POC.Status::Released);
        POC.SetRange("Prod. Order No.", OrderNo);
        POC.SetRange("Prod. Order Line No.", OrderLineNo);
        POC.SetRange("Additive", true);
        POC.SetRange("Dist. Ref. Line No.", DummyLineNo);

        if POC.FindSet() then
            repeat
                ILE.Reset();
                ILE.SetRange("Entry Type", ILE."Entry Type"::Consumption);
                ILE.SetRange("Order No.", OrderNo);
                ILE.SetRange("Order Line No.", OrderLineNo);
                ILE.SetRange("Item No.", POC."Item No.");
                if ILE.FindSet() then
                    repeat
                        Qty += -ILE.Quantity;
                    until ILE.Next() = 0;
            until POC.Next() = 0;

        exit(Qty);
    end;


    local procedure GetDummyCompLineNo(OrderNo: Code[20]; OrderLineNo: Integer; DummyItemNo: Code[20]): Integer //NEW
    var
        POC: Record "Prod. Order Component";
    begin
        POC.SetRange(Status, POC.Status::Released);
        POC.SetRange("Prod. Order No.", OrderNo);
        POC.SetRange("Prod. Order Line No.", OrderLineNo);
        POC.SetRange("Item No.", DummyItemNo);
        if POC.FindFirst() then
            exit(POC."Line No.");
        exit(0);
    end;


}
