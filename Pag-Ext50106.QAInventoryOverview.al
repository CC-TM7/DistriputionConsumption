pageextension 50106 "QA Inventory Overview" extends "CCS QA Inventory Overview"
{
    layout
    {
        addlast(Control1114200000)
        {
            field("Packages Bin"; Rec."Packages Bin") //CONTAINER
            {
                ApplicationArea = All;
            }
            field("Packages Location"; Rec."Packages Location")
            {
                ApplicationArea = All;
            }
        }
    }
}
