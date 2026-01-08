pageextension 50105 "Output Journal" extends "Output Journal"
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
                    LotNo: Code[20];
                    Expiry_Date: Date;
                    Quantity_Item: Decimal;
                    Quantity_Packages: Decimal;
                    GeneralMgmt: Codeunit "General Mgmt.";
                    TemplateRes: Record "Reservation Entry";
                    BlankDate: Date;
                    ProdOrder: Record "Production Order";
                    AddPara: Code[20];
                begin
                    if Item.Get(Rec."Item No.") then
                        if Item."Item Tracking Code" <> '' then begin
                            if ItemTracking.Get(Item."Item Tracking Code") then
                                if ItemTracking."Lot Specific Tracking" = true AND ItemTracking."Package Specific Tracking" = true then begin
                                    if ProdOrder.Get("Production Order Status"::Released, Rec."Order No.") then begin
                                        InputDialog.SetOutputJournal(true);
                                        InputDialog.SetItem(Rec."Item No.");
                                        Result := InputDialog.RunModal() = Action::Yes;
                                        if Result then begin
                                            InputDialog.GetValuesOutputJournal(LotNo, AddPara, Quantity_Item, Quantity_Packages);
                                            if LotNo = '' then begin
                                                LotNo := ProdOrder."No." + '/' + AddPara;
                                            end;
                                            TemplateRes := GeneralMgmt.CreateReservationLotAndPackage(Rec."Item No.", Rec."Variant Code", LotNo, Quantity_Item, Quantity_Packages, Database::"Item Journal Line", 6, Rec."Journal Template Name", Rec."Line No.", Rec."Journal Batch Name", 0, Rec."Location Code", true, Rec."Posting Date", BlankDate, Expiry_Date);
                                            GeneralMgmt.CreatePackageReservationsFromInput(TemplateRes, LotNo, ProdOrder."No.", Quantity_Item, Quantity_Packages);
                                        end;
                                    end;
                                end else
                                    Error('Die Artikelverfolgung (Charge + Paket) ist für den Artikel ist nicht eingerichtet!');
                        end else
                            Error('Die Artikelverfolgung (Charge + Paket) ist für den Artikel ist nicht eingerichtet!');
                end;
            }
        }
        addlast(Category_Category5)
        {
            actionref("Assign Package No. Mare_"; "Assign Package No. Mare")
            {

            }
        }
    }
}
