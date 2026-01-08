pageextension 50107 "Prod. Order Components" extends "Prod. Order Components"
{
    layout
    {
        addlast(Control1)
        {
            field("Dist. Ref. Line No."; Rec."Dist. Ref. Line No.")
            {
                ApplicationArea = All;
                Caption = 'Referenz Verteilung';
            }
            field(Additive; Rec.Additive) //CONTAINER Sonderfall noch nicht abgenommen
            {
                ApplicationArea = All;
                Caption = 'Zusatz';
            }
        }
    }
}
