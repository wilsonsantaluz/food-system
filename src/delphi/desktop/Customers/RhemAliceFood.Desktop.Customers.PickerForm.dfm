object CustomerPickerForm: TCustomerPickerForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Marcar fiado'
  ClientHeight = 560
  ClientWidth = 860
  Color = clBtnFace
  Constraints.MinHeight = 420
  Constraints.MinWidth = 700
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poMainFormCenter
  ShowHint = True
  OnKeyDown = FormKeyDown
  OnShow = FormShow
  TextHeight = 17
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 300
    Height = 40
    Align = alClient
    Padding.Left = 20
    Padding.Top = 12
    Padding.Right = 20
    Padding.Bottom = 12
    Variant = cvPage
    object HeaderCard: TRhemCard
      Left = 0
      Top = 1000
      Width = 300
      Height = 64
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Marcar fiado '#183' selecione o cliente'
      Description = 'Total faltando'
      Variant = cvTransparent
    end
    object SearchCustomers: TRhemSearchBox
      Left = 0
      Top = 2000
      Width = 400
      Height = 36
      Align = alTop
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 0
      Margins.Right = 0
      Margins.Bottom = 8
      TextHint = 'Nome ou telefone do cliente...'
      OnSearch = SearchCustomersSearch
    end
    object GridCustomers: TRhemDataGrid
      Left = 0
      Top = 0
      Width = 300
      Height = 200
      Align = alClient
      Header.AutoSizeIndex = 0
      Header.Height = 36
      Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
      KeyField = 'id'
      Dense = True
      EmptyTitle = 'Nenhum cliente'
      EmptyDescription = 'Digite o nome ou telefone e tecle Enter.'
      OnRowActivate = GridCustomersRowActivate
      OnSelectionChanged = GridCustomersSelectionChanged
      Header.Columns = <
        item
          Position = 0
          Text = 'Nome'
          Width = 260
          FieldName = 'name'
        end
        item
          Position = 1
          Text = 'Telefone'
          Width = 130
          FieldName = 'phone'
        end
        item
          Position = 2
          Text = 'Celular'
          Width = 130
          FieldName = 'phone2'
        end
        item
          Alignment = taRightJustify
          Position = 3
          Text = 'Limite de cr'#233'dito'
          Width = 140
          FieldName = 'credit_limit_cents'
          Kind = ckMoney
        end>
    end
    object FooterCard: TRhemCard
      Left = 0
      Top = 4000
      Width = 300
      Height = 48
      Align = alBottom
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 12
      Margins.Right = 0
      Margins.Bottom = 0
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      object LabelMessage: TLabel
        Left = 0
        Top = 0
        Width = 200
        Height = 24
        Align = alClient
        AutoSize = False
        Layout = tlCenter
        WordWrap = True
      end
      object ButtonBack: TRhemButton
        Left = 2000
        Top = 0
        Width = 120
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'arrow-left'
        Caption = 'Voltar'
        ModalResult = 2
      end
      object ButtonSelect: TRhemButton
        Left = 3000
        Top = 0
        Width = 140
        Height = 36
        Align = alRight
        Kind = bkPrimary
        IconName = 'check'
        Caption = 'Selecionar'
        Hint = 'Lan'#231'ar o fiado para o cliente escolhido'
        OnClick = ButtonSelectClick
      end
    end
  end
end
