page 50100 "Input Dialog Package"
{
    ApplicationArea = All;
    PageType = ConfirmationDialog;
    Caption = 'Paletten berechnen';

    layout
    {
        area(content)
        {
            field(AddPara_; AddPara)
            {
                ApplicationArea = All;
                Caption = 'Zusätzlicher Kenner';
                Visible = Output;
            }
            field(LotNo_; LotNo)
            {
                ApplicationArea = All;
                Caption = 'Chargennummer';
                Visible = NOT Output;
                trigger OnLookup(var Text: Text): Boolean
                var
                    LotInfo: Record "Lot No. Information";
                begin
                    if ItemNo = '' then
                        Error('Kein Artikelkontext gesetzt.');

                    LotInfo.SetRange("Item No.", ItemNo);

                    if Page.RunModal(Page::"Lot No. Information List", LotInfo) = Action::LookupOK then begin
                        SetLot(LotInfo."Lot No.");
                    end;
                end;
            }
            field(Quantity_Item_; Quantity_Item)
            {
                ApplicationArea = All;
                Caption = 'Menge';
            }
            field(Quantity_Packages_; Quantity_Packages)
            {
                ApplicationArea = All;
                Caption = 'Anzahl Paletten';
            }
        }
    }

    var
        ItemNo: Code[20];
        LotNo: Code[50];
        AddPara: Code[20];
        Output: Boolean;
        Quantity_Item: Decimal;
        Quantity_Packages: Integer;

    procedure GetValuesOutputJournal(var pLotNo: Code[50]; var pAddPara: Code[20]; var pQuantity_Item: Decimal; var pQuantity_Packages: Decimal)
    begin
        pLotNo := LotNo;
        pAddPara := AddPara;
        pQuantity_Item := Quantity_Item;
        pQuantity_Packages := Quantity_Packages;
    end;

    procedure GetValuesPurchaseLine(var pLotNo: Code[50]; var pQuantity_Item: Decimal; var pQuantity_Packages: Decimal)
    begin
        pLotNo := LotNo;
        pQuantity_Item := Quantity_Item;
        pQuantity_Packages := Quantity_Packages;
    end;

    procedure SetItem(ItemNoParam: Code[20])
    begin
        ItemNo := ItemNoParam;
    end;

    procedure SetLot(Lot: Code[50])
    begin
        LotNo := Lot;
    end;

    procedure SetBatch(pAddPara: Code[20])
    begin
        AddPara := pAddPara;
    end;

    procedure SetOutputJournal(pOutput: Boolean)
    begin
        Output := pOutput;
    end;
}