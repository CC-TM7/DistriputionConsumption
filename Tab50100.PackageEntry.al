table 50100 "Package Entry"
{
    DataClassification = ToBeClassified;
    DrillDownPageID = "Package Entries";
    LookupPageID = "Package Entries";

    fields
    {
        field(1; "Package No."; Code[50])
        {
            Caption = 'Package No.';
            TableRelation = "Package No. Information"."Package No." where("Item No." = field("Item No."));
        }

        field(2; "Item No."; Code[20])
        {
            Caption = 'Item No.';
            TableRelation = Item."No.";
        }
        field(3; "Location Code"; Code[10])
        {
            Caption = 'Location Code';
        }
        field(4; "Bin Code"; Code[20])
        {
            Caption = 'Bin Code';
        }
        field(5; "Lot No."; Code[50])
        {
            Caption = 'Lot No.';
            TableRelation = "Lot No. Information"."Lot No." where("Item No." = field("Item No."));
        }
        field(6; Quantity; Decimal)
        {
            Caption = 'Quantity';
        }
        field(7; "Source Type"; Option)
        {
            OptionMembers = "Warehouse Entry","Item Ledger Entry";
            Caption = 'Source Type';
        }
        field(8; "Unit of Measure Code"; Code[10])
        {
            Caption = 'Unit of Measure';
        }
    }

    keys
    {
        key(PK; "Package No.", "Location Code", "Bin Code", "Item No.", "Lot No.")
        {
            Clustered = true;
        }
    }

}
