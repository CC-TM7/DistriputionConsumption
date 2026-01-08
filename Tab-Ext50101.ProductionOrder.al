tableextension 50101 "Production Order" extends "Production Order"
{
    fields
    {
        field(50100; "Distribution Consumption"; Boolean)
        {
            Caption = 'Distribution Consumption';
            DataClassification = ToBeClassified;
        }

        // NICHT Übernehmen gibt es schon bei MARE
        field(50101; Batch; Integer)
        {
            Caption = 'Batch';
            DataClassification = ToBeClassified;
        }
    }
}
