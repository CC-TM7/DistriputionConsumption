tableextension 50106 "Package No. Information" extends "Package No. Information" //CONTAINER 01 Bearbeiten von Silonummern oder anderen Informationen
{
    fields
    {
        field(50100; Info; Text[100])
        {
            Caption = 'Info';
        }
        field(50101; "Available Quantity"; Decimal)
        {
            Caption = 'Verfügbare Menge';
            Editable = false;
            FieldClass = FlowField;
            CalcFormula = Sum("Item Ledger Entry"."Remaining Quantity" WHERE("Package No." = FIELD("Package No."), "Item No." = FIELD("Item No."), "Variant Code" = FIELD("Variant Code")));
        }
    }
}
