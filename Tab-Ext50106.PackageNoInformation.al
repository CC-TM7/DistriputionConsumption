tableextension 50106 "Package No. Information" extends "Package No. Information" //CONTAINER 01 Bearbeiten von Silonummern oder anderen Informationen
{
    fields
    {
        field(50100; Info; Text[100])
        {
            Caption = 'Info';
        }
        field(50101; "Available Quantity"; Decimal) //CCTM
        {
            Caption = 'Verfügbare Menge';
            Editable = false;
            FieldClass = FlowField;
            CalcFormula = Sum("Item Ledger Entry"."Remaining Quantity" WHERE("Lot No." = FIELD("CCO Lot No."), "Package No." = FIELD("Package No."), "Item No." = FIELD("Item No."), "Variant Code" = FIELD("Variant Code")));
        }
        field(50102; "CCO Lot No."; Code[50]) //CCTM
        {
            Caption = 'Lot No.', Comment = 'de-DE=Chargennummer';
            DataClassification = CustomerContent;
        }
        field(50103; "CCO Sell to Customer"; Code[20]) //CCTM
        {
            Caption = 'Sell to Customer', Comment = 'de-DE=Verkauf an Kunde';
            DataClassification = CustomerContent;
            TableRelation = Customer;
        }
    }
}
