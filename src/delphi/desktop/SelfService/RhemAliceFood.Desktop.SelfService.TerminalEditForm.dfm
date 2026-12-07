object TerminalEditForm: TTerminalEditForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Terminal'
  ClientHeight = 460
  ClientWidth = 560
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poMainFormCenter
  OnKeyDown = FormKeyDown
  OnShow = FormShow
  TextHeight = 15
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 560
    Height = 460
    Align = alClient
    Padding.Left = 20
    Padding.Top = 16
    Padding.Right = 20
    Padding.Bottom = 16
    Variant = cvPage
    TabOrder = 0
    object HeaderCard: TRhemCard
      Left = 20
      Top = 16
      Width = 520
      Height = 56
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Novo terminal'
      Description = 'Identifique o aparelho usado nesta filial.'
      Variant = cvTransparent
      TabOrder = 0
    end
    object DetailsCard: TRhemCard
      Left = 20
      Top = 84
      Width = 520
      Height = 242
      Align = alTop
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 12
      Margins.Right = 0
      Margins.Bottom = 0
      Padding.Left = 16
      Padding.Top = 16
      Padding.Right = 16
      Padding.Bottom = 16
      Variant = cvCard
      TabOrder = 1
      object FieldTerminalName: TRhemFormField
        Left = 16
        Top = 16
        Width = 488
        Height = 58
        Align = alTop
        Caption = 'Nome do terminal'
        Required = True
        TabOrder = 0
        object EditTerminalName: TEdit
          Left = 12
          Top = 31
          Width = 464
          Height = 21
          MaxLength = 60
          TabOrder = 0
          TextHint = 'Ex.: Tablet do sal'#227'o'
          OnChange = EditorChanged
        end
      end
      object FieldTerminalKind: TRhemFormField
        Left = 16
        Top = 74
        Width = 488
        Height = 58
        Align = alTop
        Caption = 'Tipo de aparelho'
        TabOrder = 1
        object ComboTerminalKind: TComboBox
          Left = 12
          Top = 31
          Width = 464
          Height = 23
          Style = csDropDownList
          TabOrder = 0
          OnChange = EditorChanged
          Items.Strings = (
            'Tablet do sal'#227'o'
            'Painel de exibi'#231#227'o')
        end
      end
      object CheckTerminalActive: TCheckBox
        Left = 16
        Top = 148
        Width = 488
        Height = 24
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 16
        Margins.Right = 0
        Margins.Bottom = 0
        Caption = 'Terminal ativo'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 1
        OnClick = EditorChanged
      end
      object LabelHint: TLabel
        Left = 16
        Top = 180
        Width = 488
        Height = 44
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 0
        AutoSize = False
        Caption = 'O nome '#233' definido no gerenciamento e n'#227'o muda no pareamento.'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        WordWrap = True
      end
    end
    object FooterCard: TRhemCard
      Left = 20
      Top = 404
      Width = 520
      Height = 40
      Align = alBottom
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      TabOrder = 2
      object ButtonSave: TRhemButton
        Left = 380
        Top = 0
        Width = 140
        Height = 40
        Align = alRight
        Kind = bkPrimary
        IconName = 'save'
        Caption = 'Salvar'
        TabOrder = 0
        OnClick = ButtonSaveClick
      end
      object ButtonCancel: TRhemButton
        Left = 240
        Top = 0
        Width = 132
        Height = 40
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 12
        Margins.Bottom = 0
        Kind = bkSecondary
        IconName = 'x'
        Caption = 'Cancelar'
        ModalResult = 2
        TabOrder = 1
      end
    end
    object LabelError: TLabel
      Left = 20
      Top = 356
      Width = 520
      Height = 48
      Align = alBottom
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
      Layout = tlCenter
      WordWrap = True
    end
  end
end
