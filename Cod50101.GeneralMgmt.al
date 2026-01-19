codeunit 50101 "General Mgmt."
{
    [EventSubscriber(ObjectType::Table, Database::"Lot No. Information", 'OnAfterInsertEvent', '', false, false)]
    local procedure LotNoInfoOnAfterInsert(var Rec: Record "Lot No. Information")
    var
        Item: Record Item;
        ItemVar: Record "Item Variant";
    begin
        if Rec.Description <> '' then exit;
        Item.Reset();
        if Rec."Variant Code" <> '' then begin
            if ItemVar.Get(Rec."Item No.", Rec."Variant Code") then begin
                Rec.Validate(Description, ItemVar.Description);
                Rec.Modify(true);
            end;
        end else begin
            if Item.Get(Rec."Item No.") then begin
                Rec.Validate(Description, Item.Description);
                Rec.Modify(true);
            end;
        end;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Package No. Information", 'OnAfterInsertEvent', '', false, false)]
    local procedure PackageInfoOnAfterInsert(var Rec: Record "Package No. Information")
    var
        Item: Record Item;
        ItemVar: Record "Item Variant";
        ItemLedgerEntry: Record "Item Ledger Entry";
    begin
        if Rec.Description <> '' then exit;
        Item.Reset();
        if Rec."Variant Code" <> '' then begin
            if ItemVar.Get(Rec."Item No.", Rec."Variant Code") then begin
                Rec.Validate(Description, ItemVar.Description);
                Rec.Modify(true);
            end;
        end else begin
            if Item.Get(Rec."Item No.") then begin
                Rec.Validate(Description, Item.Description);
                Rec.Modify(true);
            end;
        end;
        ItemLedgerEntry.Reset();
        ItemLedgerEntry.SetRange("Package No.", Rec."Package No.");
        if ItemLedgerEntry.FindFirst() then begin
            Rec.Validate("CCO Lot No.", ItemLedgerEntry."Lot No.");
            Rec.Modify(true);
        end;
    end;

    procedure CreateReservationLotAndPackage(ItemNo: Code[20]; VariantCode: Code[20]; LotNo: Code[50]; QtyBase: Decimal; Packages: Integer; SourceType: Integer; SourceSubtype: Integer; SourceID: Code[20]; SourceRefNo: Integer; SourceBatchName: Code[20]; SourceProdOrderLine: Integer; LocationCode: Code[10]; Positive: Boolean; ReceiptDate: Date; ShipmentDate: Date; ExpiryDate: Date): Record "Reservation Entry"
    var
        Res: Record "Reservation Entry";
    begin
        Res.Init();
        Res."Item No." := ItemNo;
        Res."Variant Code" := VariantCode;
        Res."Lot No." := LotNo;
        Res."Source Type" := SourceType;
        Res."Source Subtype" := SourceSubtype;
        Res."Source ID" := SourceID;
        Res."Source Ref. No." := SourceRefNo;
        Res."Source Batch Name" := SourceBatchName;
        Res."Source Prod. Order Line" := SourceProdOrderLine;
        Res."Creation Date" := System.Today();
        Res."Location Code" := LocationCode;
        Res."Reservation Status" := Res."Reservation Status"::Surplus;
        Res.Positive := Positive;
        Res."Expected Receipt Date" := ReceiptDate;
        Res."Shipment Date" := ShipmentDate;
        Res."Expiration Date" := ExpiryDate;
        Res."Item Tracking" := "Item Tracking Entry Type"::"Lot and Package No.";
        exit(Res);
    end;

    procedure CreatePackageReservationsFromInput(var TemplateRes: Record "Reservation Entry"; LotNo: Code[50]; ProdOrderNo: Code[50]; QtyBase: Decimal; Packages: Integer)
    var
        Res: Record "Reservation Entry";
        i: Integer;
        startSuffix: Integer;
        qtyThis: Decimal;
        remain: Decimal;
        perPkg: Decimal;
        palletCode: Code[50];
        txt: TextBuilder;
    begin
        if (LotNo = '') or (Packages <= 0) or (QtyBase = 0) then
            Error('Ungültige Eingaben: LotNr., Menge und Anzahl Paletten prüfen.');

        startSuffix := GetNextPalletSuffix(ProdOrderNo);

        perPkg := QtyBase div Packages;    // ganzzahliger Anteil
        remain := QtyBase mod Packages;    // Rest, der übrigbleibt

        txt.AppendLine('Folgende Paletten wurden angelegt:');

        for i := 1 to Packages do begin
            qtyThis := perPkg;
            if (i = Packages) and (remain > 0) then
                qtyThis := qtyThis + remain; // Rest auf die letzte Palette legen

            palletCode := StrSubstNo('%1/%2', ProdOrderNo, Pad3(startSuffix + i)); // Lot + 01..99 -> Ändern

            txt.AppendLine(palletCode);

            Res.Init();
            Res.TransferFields(TemplateRes);
            Res.Validate("Package No.", palletCode);
            Res.Validate("Quantity (Base)", qtyThis);
            Res.Insert();
        end;
        Message(txt.ToText());
    end;

    local procedure GetNextPalletSuffix(ProdOrderNo: Code[50]): Integer
    var
        Res: Record "Reservation Entry";
        Package: Record "Package No. Information";
        maxSuffix: Integer;
        s: Integer;
    begin
        maxSuffix := 0;
        Res.Reset();
        Res.SetFilter("Package No.", ProdOrderNo + '*');
        if Res.FindSet() then begin
            repeat
                s := TryParseSuffixFromPalletCode(Res."Package No.", ProdOrderNo);
                if s > maxSuffix then
                    maxSuffix := s;
            until Res.Next() = 0;
        end else begin
            Package.Reset();
            Package.SetFilter("Package No.", ProdOrderNo + '*');
            if Package.FindSet() then begin
                repeat
                    s := TryParseSuffixFromPalletCode(Package."Package No.", ProdOrderNo);
                    if s > maxSuffix then
                        maxSuffix := s;
                until Package.Next() = 0;
            end;
        end;
        exit(maxSuffix); // liefert 0, wenn noch keine vorhanden → wir starten bei 001
    end;

    local procedure TryParseSuffixFromPalletCode(PalletCode: Code[50]; ProdOrderNo: Code[50]): Integer
    var
        tail: Text;
        n: Integer;
    begin
        if CopyStr(PalletCode, 1, StrLen(ProdOrderNo)) <> ProdOrderNo then
            exit(0);

        // Änderung: jetzt 3-stellige Suffixe berücksichtigen
        tail := CopyStr(PalletCode, StrLen(ProdOrderNo) + 2); // Teil hinter der '/'
        if (StrLen(tail) = 3) then
            if Evaluate(n, tail) then
                exit(n);
        exit(0);
    end;

    local procedure Pad3(n: Integer): Text[3]
    var
        s: Text;
    begin
        if n < 1 then
            n := 1;
        if n > 999 then
            Error('Maximale Palettennummer 999 überschritten (Wert: %1).', n);

        s := Format(n);
        case StrLen(s) of
            1:
                exit('00' + s);
            2:
                exit('0' + s);
            3:
                exit(s);
        end;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Item Tracking Data Collection", OnSelectMultipleTrackingNoOnBeforeAutoSelectTrackingNo, '', false, false)] //CONTAINER 01 Automatische Auswahl der Pakete Artikelverfolgung aufheben
    local procedure OnSelectMultipleTrackingNoOnBeforeAutoSelectTrackingNo(var SkipAutoSelectTrackingNo: Boolean)
    begin
        SkipAutoSelectTrackingNo := true;
    end;

}
