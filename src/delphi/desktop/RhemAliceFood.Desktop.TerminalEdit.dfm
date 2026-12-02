object TerminalEditForm: TTerminalEditForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Terminal'
  ClientHeight = 380
  ClientWidth = 520
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poMainFormCenter
  OnKeyDown = FormKeyDown
  OnShow = FormShow
  TextHeight = 17
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 520
    Height = 380
    Align = alClient
    Padding.Left = 20
    Padding.Top = 14
    Padding.Right = 20
    Padding.Bottom = 14
    Variant = cvPage
    object HeaderCard: TRhemCard
      Left = 20
      Top = 14
      Width = 480
      Height = 56
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 6
      Title = 'Novo terminal'
      Description = 'Apelido opcional; a mesa '#233' definida no atendimento.'
      Variant = cvTransparent
    end
    object FieldTerminalName: TRhemFormField
      Left = 20
      Top = 120
      Width = 480
      Height = 58
      Caption = 'Apelido do terminal (opcional)'
      object EditTerminalName: TEdit
        Left = 12
        Top = 31
        Width = 456
        Height = 25
        MaxLength = 60
        TabOrder = 0
        TextHint = 'Ex.: Tablet do sal'#227'o'
      end
    end
    object CheckTerminalActive: TCheckBox
      Left = 20
      Top = 190
      Width = 480
      Height = 24
      Caption = 'Terminal ativo'
      TabOrder = 0
    end
    object LabelHint: TLabel
      Left = 20
      Top = 220
      Width = 480
      Height = 44
      AutoSize = False
      Caption = 'Em branco: o nome '#233' sugerido pelo aparelho no pareamento.'
      WordWrap = True
    end
    object FooterCard: TRhemCard
      Left = 20
      Top = 326
      Width = 480
      Height = 40
      Align = alBottom
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      object ButtonSave: TRhemButton
        Left = 340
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
        Left = 200
        Top = 0
        Width = 132
        Height = 40
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'x'
        Caption = 'Cancelar'
        ModalResult = 2
        TabOrder = 1
      end
    end
    object LabelError: TLabel
      Left = 20
      Top = 286
      Width = 480
      Height = 24
      Align = alBottom
      AutoSize = False
      Layout = tlCenter
      WordWrap = False
    end
  end
end
