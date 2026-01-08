pageextension 50109 "Item Tracking Summary" extends "Item Tracking Summary" //CONTAINER 01 Für die Auswahl der Pakete im Verkauf
{
    actions
    {
        addlast(Processing)
        {
            action(AutofillQtyToHandle)
            {
                ApplicationArea = ItemTracking;
                Caption = 'Menge zuweisen - Mare';
                Image = AutofillQtyToHandle;

                trigger OnAction()
                var
                    SavedView: Text;
                begin
                    SavedView := Rec.GetView(false);
                    CurrPage.SetSelectionFilter(Rec);
                    if Rec.FindFirst() then
                        repeat
                            Rec.Validate("Selected Quantity", Rec."Total Available Quantity");
                            Rec.Modify();
                        until Rec.Next() = 0;
                    Rec.CalcSums("Selected Quantity");
                    CurrPage.Update(false);
                    //FIXME Anischt wieder auf die ursprünglichen Datensätze wiederherstellen, und auch die Gesamt ausgewählte Menge korrekt berechnet wird.
                    //Rec.Reset();
                    //Rec.SetView(SavedView);
                    //CurrPage.Update(false);
                end;
            }
            action(DeleteQtyToHandle)
            {
                ApplicationArea = ItemTracking;
                Caption = 'Menge löschen - Mare';
                Image = DeleteQtyToHandle;

                trigger OnAction()
                var
                    SavedView: Text;
                begin
                    SavedView := Rec.GetView(false);
                    //CurrPage.SetSelectionFilter(Rec);
                    if Rec.FindFirst() then
                        repeat
                            Rec.Validate("Selected Quantity", 0);
                            Rec.Modify();
                        until Rec.Next() = 0;
                    Rec.Reset();
                    Rec.SetView(SavedView);
                    Rec.UpdateAvailable();
                    CurrPage.Update(false);
                end;
            }
        }
    }
}
