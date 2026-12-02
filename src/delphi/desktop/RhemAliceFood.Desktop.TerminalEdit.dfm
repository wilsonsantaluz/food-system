object TerminalEditForm: TTerminalEditForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Terminal'
  ClientHeight = 330
  ClientWidth = 540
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
    Width = 540
    Height = 330
    Align = alClient
    Padding.Left = 24
    Padding.Top = 16
    Padding.Right = 24
    Padding.Bottom = 16
    Variant = cvPage
    object HeaderCard: TRhemCard
      Left = 0
      Top = 0
      Width = 492
      Height = 64
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Novo terminal'
      Description = 'Apelido opcional. A mesa '#233' definida no atendimento.'
      Variant = cvTransparent
    end
    object FieldTerminalName: TRhemFormField
      Left = 0
      Top = 64
      Width = 492
      Height = 58
      Align = alTop
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 0
      Margins.Right = 0
      Margins.Bottom = 12
      Caption = 'Apelido do terminal (opcional)'
      object EditTerminalName: TEdit
        Left = 12
        Top = 31
        Width = 468
        Height = 25
        MaxLength = 60
        TabOrder = 0
        TextHint = 'Ex.: Tablet do sal'#227'o'
      end
    end
    object CheckTerminalActive: TCheckBox
      Left = 0
      Top = 222
      Width = 492
      Height = 24
      Caption = 'Terminal ativo'
      TabOrder = 1
    end
    object LabelHint: TLabel
      Left = 0
      Top = 250
      Width = 492
      Height = 40
      AutoSize = False
      Caption = 'Em branco: o nome '#233' sugerido pelo aparelho no pareamento. Depois de salvar, use Parear.'
      WordWrap = True
    end
    object FooterCard: TRhemCard
      Left = 0
      Top = 298
      Width = 492
      Height = 36
      Align = alBottom
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      object LabelError: TLabel
        Left = 0
        Top = 0
        Width = 220
        Height = 36
        Align = alClient
        AutoSize = False
        Layout = tlCenter
        WordWrap = True
      end
      object ButtonSave: TRhemButton
        Left = 352
        Top = 0
        Width = 140
        Height = 36
        Align = alRight
        Kind = bkPrimary
        IconName = 'save'
        Caption = 'Salvar'
        TabOrder = 0
        OnClick = ButtonSaveClick
      end
      object ButtonCancel: TRhemButton
        Left = 212
        Top = 0
        Width = 132
        Height = 36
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
  end
end
