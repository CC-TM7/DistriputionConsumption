tableextension 50104 "Prod. Order Component" extends "Prod. Order Component"
{
    fields
    {
        field(50104; "Dist. Ref. Line No."; Integer)
        {
            Caption = 'Distribution Reference Line No.';
            TableRelation = "Prod. Order Component"."Line No." where(Status = field(Status), "Prod. Order No." = field("Prod. Order No."), "Prod. Order Line No." = field("Prod. Order Line No."));
        }
        field(50105; Additive; Boolean) //NEW
        {
            Caption = 'Additive';
            trigger OnValidate()
            begin
                if Additive then begin
                    if "Dist. Ref. Line No." = 0 then
                        Error('Die Verteilungsreferenznummer muss gesetzt sein, bevor Sie den Additiv-Kenner aktivieren.');
                end;
            end;
        }
    }
}
