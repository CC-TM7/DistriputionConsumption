tableextension 50102 "Item Journal Line" extends "Item Journal Line"
{
    fields
    {
        field(50100; "Distribution Consumption"; Boolean)
        {
            Caption = 'Distribution Consumption';
            DataClassification = ToBeClassified;
        }
        field(50105; Additive; Boolean) //NEW
        {
            Caption = 'Additive';
            Editable = false;
        }
    }
}
