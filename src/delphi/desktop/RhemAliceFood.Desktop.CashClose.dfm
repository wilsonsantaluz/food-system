object CashCloseForm: TCashCloseForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Fechar caixa'
  ClientHeight = 560
  ClientWidth = 640
  Color = clBtnFace
  Constraints.MinHeight = 460
  Constraints.MinWidth = 560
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
      Title = 'Fechar caixa (fechamento cego)'
      Description = 'Conte cada forma e informe o valor. O esperado e a diferen'#231'a aparecem depois de fechar.'
      Variant = cvTransparent
    end
    object GridCount: TRhemDataGrid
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
      EmptyTitle = 'Sem formas'
      EmptyDescription = ''
      OnSelectionChanged = GridCountSelectionChanged
      OnRowActivate = GridCountRowActivate
      Header.Columns = <
        item
          Position = 0
          Text = 'Forma'
          Width = 260
          FieldName = 'description'
        end
        item
          Position = 1
          Text = 'Contado (R$)'
          Width = 140
          FieldName = 'counted'
        end>
    end
    object CountRow: TRhemCard
      Left = 0
      Top = 3000
      Width = 300
      Height = 40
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
      object FieldCounted: TRhemFormField
        Left = 0
        Top = 0
        Width = 200
        Height = 58
        Align = alClient
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 12
        Margins.Bottom = 0
        Caption = 'Valor contado'
        object EditCounted: TEdit
          Left = 12
          Top = 31
          Width = 176
          Height = 21
          MaxLength = 15
        end
      end
      object ButtonSet: TRhemButton
        Left = 2000
        Top = 0
        Width = 130
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 22
        Margins.Right = 0
        Margins.Bottom = 0
        IconName = 'check'
        Caption = 'Informar'
        Hint = 'Gravar o valor na forma selecionada (Enter)'
        OnClick = ButtonSetClick
      end
    end
    object FieldNote: TRhemFormField
      Left = 0
      Top = 4000
      Width = 200
      Height = 58
      Align = alBottom
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 8
      Margins.Right = 0
      Margins.Bottom = 0
      Caption = 'Observa'#231#227'o do fechamento'
      object EditNote: TEdit
        Left = 12
        Top = 31
        Width = 176
        Height = 21
        MaxLength = 200
      end
    end
    object FooterCard: TRhemCard
      Left = 0
      Top = 5000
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
      object ButtonClose: TRhemButton
        Left = 3000
        Top = 0
        Width = 160
        Height = 36
        Align = alRight
        Kind = bkDanger
        IconName = 'check'
        Caption = 'Fechar caixa'
        OnClick = ButtonCloseClick
      end
    end
  end
end
