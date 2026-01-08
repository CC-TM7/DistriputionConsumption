tableextension 50103 "QA Inventory Overview" extends "CCS QA Inventory Overview"
{
    fields
    {
        field(50100; "Packages Bin"; Integer) //CONTAINER
        {
            Caption = 'Pakete/Paletten Lagerplatz';
            FieldClass = FlowField;
            CalcFormula = count("Package Entry" where("Item No." = field("Item No."), "Lot No." = field("Lot No."), "Location Code" = field("Location Code"), "Bin Code" = field("Bin Code")));
        }
        field(50101; "Packages Location"; Integer)
        {
            Caption = 'Pakete/Paletten Lagerort';
            FieldClass = FlowField;
            CalcFormula = count("Item Ledger Entry" where("Item No." = field("Item No."), "Lot No." = field("Lot No."), "Location Code" = field("Location Code"), "Package No." = Filter(<> ''), "Open" = Filter(true)));
        }
    }
}