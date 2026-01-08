codeunit 50102 "Package Entry Mgt." //CONTAINER
{
    [EventSubscriber(ObjectType::Table, Database::"Warehouse Entry", 'OnAfterValidateEvent', 'Entry No.', false, false)] //CONTAINER //Event suchen
    local procedure OnAfterInsertWarehouseEntry()
    var
        Mgmt: Codeunit "Package Entry Mgt.";
    begin
        // Mgmt.UpdatePackageLedger();
    end;

    procedure UpdatePackageLedger(CalcAll: Boolean)
    var
        PkgLedger: Record "Package Entry";
        WhseLoc: Record Location;
    begin
        if CalcAll then
            PkgLedger.DeleteAll();

        //Lagerorte mit Lagerplatzverwaltung → Warehouse Entries saldieren
        WhseLoc.Reset();
        WhseLoc.SetRange("Bin Mandatory", true);
        if WhseLoc.FindSet() then
            repeat
                ProcessWarehouseEntries(WhseLoc.Code, PkgLedger, CalcAll); //CONTAINER //Testen und prüfen, warum Lagerplatzumlagerungen nicht korrekt berechnet werden
            until WhseLoc.Next() = 0;

        //Lagerorte ohne Lagerplatzverwaltung → offene Item Ledger Entries übernehmen
        WhseLoc.Reset();
        WhseLoc.SetRange("Bin Mandatory", false);
        if WhseLoc.FindSet() then
            repeat
                ProcessItemLedgerEntries(WhseLoc.Code, PkgLedger);
            until WhseLoc.Next() = 0;

        PkgLedger.Reset();
        PkgLedger.SetFilter(Quantity, '<= %1', 0);
        if PkgLedger.FindSet() then
            PkgLedger.DeleteAll();
    end;

    local procedure ProcessWarehouseEntries(LocationCode: Code[10]; var PkgLedger: Record "Package Entry"; CalcAll: Boolean)
    var
        WhseEntry: Record "Warehouse Entry";
        TempAgg: Record "Warehouse Entry" temporary;
        TempEntryNo: Integer;
    begin
        TempEntryNo := 1;

        WhseEntry.SetRange("Location Code", LocationCode);
        WhseEntry.SetFilter("Package No.", '<> %1', '');
        if not CalcAll then
            WhseEntry.SetRange("Package Entry Calculated", false);

        if WhseEntry.FindSet() then
            repeat
                TempAgg.Reset();
                TempAgg.SetRange("Package No.", WhseEntry."Package No.");
                TempAgg.SetRange("Item No.", WhseEntry."Item No.");
                TempAgg.SetRange("Lot No.", WhseEntry."Lot No.");
                TempAgg.SetRange("Bin Code", WhseEntry."Bin Code");

                if TempAgg.FindFirst() then begin
                    TempAgg.Quantity += WhseEntry.Quantity;
                    TempAgg.Modify();
                end else begin
                    TempAgg.Init();
                    TempAgg."Entry No." := TempEntryNo;
                    TempAgg."Package No." := WhseEntry."Package No.";
                    TempAgg."Item No." := WhseEntry."Item No.";
                    TempAgg."Unit of Measure Code" := WhseEntry."Unit of Measure Code";
                    TempAgg."Lot No." := WhseEntry."Lot No.";
                    TempAgg."Location Code" := WhseEntry."Location Code";
                    TempAgg."Bin Code" := WhseEntry."Bin Code";
                    TempAgg.Quantity := WhseEntry.Quantity;
                    TempAgg.Insert(false);
                    TempEntryNo += 1;
                end;
                WhseEntry."Package Entry Calculated" := true;
                WhseEntry.Modify();
            until WhseEntry.Next() = 0;

        TempAgg.Reset();

        if TempAgg.FindSet() then
            repeat
                if TempAgg.Quantity > 0 then begin
                    if not PkgLedger.Get(
                            TempAgg."Package No.",
                            TempAgg."Location Code",
                            TempAgg."Bin Code",
                            TempAgg."Item No.",
                            TempAgg."Lot No.") then begin
                        PkgLedger.Init();
                        PkgLedger."Package No." := TempAgg."Package No.";
                        PkgLedger."Item No." := TempAgg."Item No.";
                        PkgLedger."Unit of Measure Code" := TempAgg."Unit of Measure Code";
                        PkgLedger."Location Code" := TempAgg."Location Code";
                        PkgLedger."Bin Code" := TempAgg."Bin Code";
                        PkgLedger."Lot No." := TempAgg."Lot No.";
                        PkgLedger."Source Type" := PkgLedger."Source Type"::"Warehouse Entry";
                        PkgLedger.Quantity := TempAgg.Quantity;
                        PkgLedger.Insert();
                    end else begin
                        PkgLedger.Quantity += TempAgg.Quantity;
                        PkgLedger.Modify();
                    end;
                end;
            until TempAgg.Next() = 0;
    end;

    local procedure ProcessItemLedgerEntries(LocationCode: Code[10]; var PkgLedger: Record "Package Entry")
    var
        ItemLedgEntry: Record "Item Ledger Entry";
    begin
        ItemLedgEntry.SetRange("Location Code", LocationCode);
        ItemLedgEntry.SetRange(Open, true);
        ItemLedgEntry.SetFilter("Remaining Quantity", '> %1', 0);
        ItemLedgEntry.SetFilter("Package No.", '<> %1', '');

        if ItemLedgEntry.FindSet() then
            repeat
                InsertOrUpdatePkgLedgerFromItemLedgEntry(ItemLedgEntry, PkgLedger);
            until ItemLedgEntry.Next() = 0;
    end;

    local procedure InsertOrUpdatePkgLedgerFromItemLedgEntry(ItemLedgEntry: Record "Item Ledger Entry"; var PkgLedger: Record "Package Entry")
    begin
        if not PkgLedger.Get(
                ItemLedgEntry."Package No.",
                ItemLedgEntry."Location Code",
                '', // kein Lagerplatz
                ItemLedgEntry."Item No.",
                ItemLedgEntry."Lot No.") then begin
            PkgLedger.Init();
            PkgLedger."Package No." := ItemLedgEntry."Package No.";
            PkgLedger."Item No." := ItemLedgEntry."Item No.";
            PkgLedger."Unit of Measure Code" := ItemLedgEntry."Unit of Measure Code";
            PkgLedger."Location Code" := ItemLedgEntry."Location Code";
            PkgLedger."Bin Code" := '';
            PkgLedger."Lot No." := ItemLedgEntry."Lot No.";
            PkgLedger."Source Type" := PkgLedger."Source Type"::"Item Ledger Entry";
            PkgLedger.Quantity := ItemLedgEntry."Remaining Quantity";
            PkgLedger.Insert();
        end else begin
            PkgLedger.Quantity += ItemLedgEntry."Remaining Quantity";
            PkgLedger.Modify();
        end;
    end;
}
