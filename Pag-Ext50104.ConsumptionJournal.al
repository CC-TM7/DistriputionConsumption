pageextension 50104 "Consumption Journal" extends "Consumption Journal"
{
    layout
    {
        addlast(Control1)
        {
            field("Distribution Consumption"; Rec."Distribution Consumption")
            {
                ApplicationArea = All;
                CaptionML = ENU = 'Distribution Consumption', DEU = 'Verteilung Verbrauch', DEA = 'Verteilung Verbrauch';
            }
        }
    }
    actions
    {
        addfirst(Processing)
        {
            action(DistributeConsumption)
            {
                Caption = 'Verbrauch verteilen';
                Image = Split;
                ApplicationArea = All;
                Promoted = true;
                PromotedIsBig = true;
                PromotedCategory = Process;

                trigger OnAction()
                var
                    JnlLine: Record "Item Journal Line";
                    DistMgt: Codeunit "Consumption Distribution Mgt.";
                    CntCreated: Integer;
                begin
                    CurrPage.SetSelectionFilter(JnlLine);
                    JnlLine.SetRange("Distribution Consumption", false);
                    JnlLine.SetRange(Additive, false); //NEW
                    if JnlLine.FindSet() then begin
                        repeat
                            CntCreated += DistMgt.DistributeLine(JnlLine);
                        until JnlLine.Next() = 0;
                        Message('%1 neue Zeile(n) erstellt. Die Originalzeile(n) wurden gesperrt ("Verteilung Verbrauch" = JA).', CntCreated);
                    end else
                        Message('Bitte wählen Sie Zeile(n) aus, die "Verteilung Verbrauch" = NEIN gesetzt sind.');
                end;
            }
            action(DeleteAlreadyDistributeConsumption)
            {
                Caption = 'Verteilte Zeilen löschen';
                Image = DeleteExpiredComponents;
                ApplicationArea = All;
                Promoted = true;
                PromotedIsBig = true;
                PromotedCategory = Process;

                trigger OnAction()
                var
                    JnlLine: Record "Item Journal Line";
                    Res: Record "Reservation Entry";
                    DistMgt: Codeunit "Consumption Distribution Mgt.";
                    LinesDel: Integer;
                begin
                    JnlLine.SetRange("Distribution Consumption", true);
                    JnlLine.SetRange("Entry Type", "Item Ledger Entry Type"::Consumption);
                    if JnlLine.FindSet() then begin
                        repeat
                            Res.Reset();
                            Res.SetRange("Source Type", 83);
                            Res.SetRange("Source Subtype", 5);
                            Res.SetRange("Source ID", JnlLine."Journal Template Name");
                            Res.SetRange("Source Batch Name", JnlLine."Journal Batch Name");
                            Res.SetRange("Source Ref. No.", JnlLine."Line No.");
                            if Res.FindLast() then Res.DeleteAll();
                            JnlLine.Delete();
                            LinesDel += 1;
                        until JnlLine.Next() = 0;

                        Message('%1 Buchblattzeilen mit "Verteilung Verbrauch" = JA wurden gelöscht.', LinesDel);
                    end else
                        Message('Keine Buchblattzeilen mit "Verteilung Verbrauch" = JA gefunden!', LinesDel);
                end;
            }
        }
    }
}
