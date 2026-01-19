pageextension 50110 "Package No. Information List" extends "Package No. Information List" //CONTAINER 01 Bearbeiten von Silonummern oder anderen Informationen
{
    Editable = true;

    layout
    {
        addlast(Control1)
        {
            field(Info; Rec.Info)
            {
                ApplicationArea = All;
            }
            field("Available Quantity"; Rec."Available Quantity")
            {
                ApplicationArea = All;
                Editable = false;
            }
            field("CCO Lot No."; Rec."CCO Lot No.")
            {
                ApplicationArea = All;
            }
            field("CCO Sell to Customer"; Rec."CCO Sell to Customer")
            {
                ApplicationArea = All;
            }
        }
    }
    actions
    {
        addlast(processing)
        {
            action(AsignCustomer)
            {
                Caption = 'Assign Sell-to Customer';
                ApplicationArea = All;
                Image = Customer;
                trigger OnAction()
                var
                    PackageNoInfoRec: Record "Package No. Information";
                    CustomerRec: Record Customer;
                begin
                    if Rec.IsEmpty() then
                        exit;
                    CurrPage.SetSelectionFilter(PackageNoInfoRec);
                    // Open Customer lookup and get chosen customer
                    if PAGE.RunModal(Page::"Customer List", CustomerRec) = Action::LookupOK then begin
                        // Apply selected customer to all selected Package No. Information records
                        if PackageNoInfoRec.FindSet() then
                            repeat
                                PackageNoInfoRec."CCO Sell to Customer" := CustomerRec."No.";
                                PackageNoInfoRec.Modify();
                            until PackageNoInfoRec.Next() = 0;
                        CurrPage.Update();
                    end;
                end;
            }
            action(SetLotNo)
            {
                Caption = 'Set Lot No.';
                ApplicationArea = All;
                Image = MachineCenterLoad;
                trigger OnAction()
                var
                    PackageNoInfoRec: Record "Package No. Information";
                    itemledgerentry: Record "Item Ledger Entry";
                    LotNo: Code[50];
                begin
                    if Rec.IsEmpty() then
                        exit;

                    if PackageNoInfoRec.FindSet() then
                        repeat
                            itemledgerentry.Reset();
                            itemledgerentry.SetRange("Package No.", PackageNoInfoRec."Package No.");
                            if itemledgerentry.FindFirst() then begin
                                PackageNoInfoRec."CCO Lot No." := itemledgerentry."Lot No.";
                                PackageNoInfoRec.Modify();
                            end;
                        until PackageNoInfoRec.Next() = 0;
                    CurrPage.Update();
                end;
            }
        }
    }
}
