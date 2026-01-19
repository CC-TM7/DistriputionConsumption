pageextension 50111 "Package No. Information Card" extends "Package No. Information Card" //CONTAINER 01 Bearbeiten von Silonummern oder anderen Informationen
{
    layout
    {
        addlast(General)
        {
            field(Info; Rec.Info)
            {
                ApplicationArea = All;
            }
            field("Available Quantity"; Rec."Available Quantity")
            {
                ApplicationArea = All;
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
}
