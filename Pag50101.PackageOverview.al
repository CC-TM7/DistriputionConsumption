page 50101 "Package Entries" //CONTAINER
{
    ApplicationArea = All;
    Caption = 'Paket/Paletten Übersicht';
    PageType = List;
    SourceTable = "Package Entry";
    UsageCategory = Lists;

    layout
    {
        area(content)
        {
            repeater(Group)
            {
                field("Package No."; Rec."Package No.")
                {
                    ApplicationArea = All;
                }
                field("Item No."; Rec."Item No.")
                {
                    ApplicationArea = All;
                }
                field(Quantity; Rec.Quantity)
                {
                    ApplicationArea = All;
                }
                field("Unit of Measure"; Rec."Unit of Measure Code")
                {
                    ApplicationArea = All;
                }
                field("Lot No."; Rec."Lot No.")
                {
                    ApplicationArea = All;
                }
                field("Location Code"; Rec."Location Code")
                {
                    ApplicationArea = All;
                }
                field("Bin Code"; Rec."Bin Code")
                {
                    ApplicationArea = All;
                }
                field("Source Type"; Rec."Source Type")
                {
                    ApplicationArea = All;
                }
            }
        }
    }

    actions
    {
        area(processing)
        {
            action(Update)
            {
                Caption = 'Update Package Ledger';
                Image = Refresh;
                ApplicationArea = All;

                trigger OnAction()
                var
                    PkgMgt: Codeunit "Package Entry Mgt.";
                begin
                    PkgMgt.UpdatePackageLedger(true);
                    CurrPage.Update();
                end;
            }
            action(Reset)
            {
                Caption = 'Reset';
                Image = Restore;
                ApplicationArea = All;

                trigger OnAction()
                var
                    WarehouseEntry: Record "Warehouse Entry";
                begin
                    WarehouseEntry.SetRange("Package Entry Calculated", true);
                    if WarehouseEntry.FindSet()
                    then
                        repeat
                            WarehouseEntry."Package Entry Calculated" := false;
                            WarehouseEntry.Modify();
                        until WarehouseEntry.Next() = 0;
                end;
            }
        }
    }

    trigger OnOpenPage()
    var
        Mgmt: Codeunit "Package Entry Mgt.";
    begin
        Mgmt.UpdatePackageLedger(false);
    end;
}
