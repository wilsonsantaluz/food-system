object RhemDialogForm: TRhemDialogForm
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'RhemAlice-Food'
  ClientHeight = 340
  ClientWidth = 560
  Color = clBtnFace
  Constraints.MinHeight = 300
  Constraints.MinWidth = 520
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poMainFormCenter
  OnKeyDown = FormKeyDown
  OnShow = FormShow
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 560
    Height = 340
    Align = alClient
    Padding.Left = 12
    Padding.Top = 12
    Padding.Right = 12
    Padding.Bottom = 12
    Variant = cvPage
    TabOrder = 0
    object DialogCard: TRhemCard
      Left = 12
      Top = 12
      Width = 536
      Height = 316
      Align = alClient
      Padding.Left = 24
      Padding.Top = 20
      Padding.Right = 24
      Padding.Bottom = 16
      Variant = cvElevated
      TabOrder = 0
      object Actions: TRhemCard
        Left = 24
        Top = 252
        Width = 488
        Height = 48
        Align = alBottom
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 0
        Padding.Left = 4
        Padding.Top = 4
        Padding.Right = 4
        Padding.Bottom = 4
        Variant = cvSubtle
        TabOrder = 0
        object ButtonConfirm: TRhemButton
          Left = 344
          Top = 4
          Width = 140
          Height = 40
          Align = alRight
          Kind = bkPrimary
          Caption = 'Confirmar'
          TabOrder = 0
        end
        object ButtonCancel: TRhemButton
          Left = 196
          Top = 4
          Width = 140
          Height = 40
          Align = alRight
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 0
          Kind = bkSecondary
          Caption = 'Cancelar'
          TabOrder = 1
        end
      end
      object IconImage: TImage
        Left = 24
        Top = 20
        Width = 488
        Height = 64
        Align = alTop
        Center = True
        Proportional = True
        Transparent = True
        ExplicitTop = 20
      end
      object LabelTitle: TLabel
        Left = 24
        Top = 84
        Width = 488
        Height = 30
        Align = alTop
        Alignment = taCenter
        AutoSize = False
        Caption = 'T'#237'tulo'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -19
        Font.Name = 'Segoe UI'
        Font.Style = [fsBold]
        ParentFont = False
        Layout = tlCenter
      end
      object LabelMessage: TLabel
        Left = 24
        Top = 114
        Width = 488
        Height = 68
        Align = alTop
        Alignment = taCenter
        AutoSize = False
        Caption = 'Mensagem'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -13
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        Layout = tlTop
        WordWrap = True
      end
      object FieldInput: TRhemFormField
        Left = 24
        Top = 182
        Width = 488
        Height = 78
        Align = alTop
        Caption = 'Valor'
        TabOrder = 3
        Visible = False
        object EditInput: TEdit
          Left = 12
          Top = 31
          Width = 464
          Height = 25
          MaxLength = 500
          TabOrder = 0
        end
      end
      object FieldInput2: TRhemFormField
        Left = 24
        Top = 260
        Width = 488
        Height = 78
        Align = alTop
        Caption = 'Valor 2'
        TabOrder = 4
        Visible = False
        object EditInput2: TEdit
          Left = 12
          Top = 31
          Width = 464
          Height = 25
          MaxLength = 500
          TabOrder = 0
        end
      end
      object FieldInput3: TRhemFormField
        Left = 24
        Top = 338
        Width = 488
        Height = 78
        Align = alTop
        Caption = 'Valor 3'
        TabOrder = 5
        Visible = False
        object EditInput3: TEdit
          Left = 12
          Top = 31
          Width = 464
          Height = 25
          MaxLength = 500
          TabOrder = 0
        end
      end
      object FieldInput4: TRhemFormField
        Left = 24
        Top = 416
        Width = 488
        Height = 78
        Align = alTop
        Caption = 'Valor 4'
        TabOrder = 6
        Visible = False
        object EditInput4: TEdit
          Left = 12
          Top = 31
          Width = 464
          Height = 25
          MaxLength = 500
          TabOrder = 0
        end
      end
    end
  end
end
