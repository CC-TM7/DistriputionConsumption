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
        }
    }
}
