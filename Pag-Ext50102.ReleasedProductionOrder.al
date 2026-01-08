pageextension 50102 "Released Production Order" extends "Released Production Order"
{
    layout
    {
        addafter("Source No.")
        {
            field("Distribution Consumption"; Rec."Distribution Consumption")
            {
                ApplicationArea = All;
                CaptionML = ENU = 'Distribution Consumption', DEU = 'Verteilung Verbrauch', DEA = 'Verteilung Verbrauch';
            }

            // NICHT Übernehmen gibt es schon bei MARE
            field(Batch; Rec.Batch)
            {
                ApplicationArea = All;
                CaptionML = ENU = 'Batch', DEU = 'Batch Anzahl', DEA = 'Batch Anzahl';
            }
        }
    }
}
