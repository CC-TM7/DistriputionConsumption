pageextension 50103 "Purchase Order Subform" extends "Purchase Order Subform"
{
    actions
    {
        addafter("Item Tracking Lines")
        {
            action("Assign Package No. Mare")
            {
                ApplicationArea = ItemTracking;
                Caption = 'Paketnummern zuweisen - Mare';
                Image = CalculateWarehouseAdjustment;
                ToolTip = 'Erstelle die Artikelverfolgung (Lot + Paletten) für die aktuelle Zeile.';

                trigger OnAction()
                var
                    Item: Record Item;
                    ItemTracking: Record "Item Tracking Code";
                    InputDialog: Page "Input Dialog Package";
                    Result: Boolean;
                    LotNo: Code[50];
                    Expiry_Date: Date;
                    Quantity_Item: Decimal;
                    Quantity_Packages: Decimal;
                    GeneralMgmt: Codeunit "General Mgmt.";
                    TemplateRes: Record "Reservation Entry";
                    BlankDate: Date;
                begin
                    if Item.Get(Rec."No.") then
                        if Item."Item Tracking Code" <> '' then begin
                            if ItemTracking.Get(Item."Item Tracking Code") then
                                if ItemTracking."Lot Specific Tracking" = true AND ItemTracking."Package Specific Tracking" = true then begin
                                    InputDialog.SetItem(Rec."No.");
                                    Result := InputDialog.RunModal() = Action::Yes;
                                    if Result then begin
                                        InputDialog.GetValuesPurchaseLine(LotNo, Quantity_Item, Quantity_Packages);

                                        TemplateRes := GeneralMgmt.CreateReservationLotAndPackage(Rec."No.", Rec."Variant Code", LotNo, Quantity_Item, Quantity_Packages, Database::"Purchase Line", 1, Rec."Document No.", Rec."Line No.", '', 0, Rec."Location Code", true, Rec."Planned Receipt Date", BlankDate, Expiry_Date);

                                        GeneralMgmt.CreatePackageReservationsFromInput(TemplateRes, LotNo, LotNo, Quantity_Item, Quantity_Packages);
                                        //Message('Es wurde(n) %1 Palette(n) zu der Lotnr. %2 angelegt.', Quantity_Packages, LotNo);
                                    end;
                                end else
                                    Error('Die Artikelverfolgung (Charge + Paket) ist für den Artikel ist nicht eingerichtet!');
                        end else
                            Error('Die Artikelverfolgung (Charge + Paket) ist für den Artikel ist nicht eingerichtet!');
                end;
            }
        }
    }
}
