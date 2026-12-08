object UpdateForm: TUpdateForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Atualiza'#231#227'o dispon'#237'vel'
  ClientHeight = 480
  ClientWidth = 560
  Color = clBtnFace
  Constraints.MinHeight = 480
  Constraints.MinWidth = 560
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  TextHeight = 17
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 560
    Height = 480
    Align = alClient
    Padding.Left = 16
    Padding.Top = 16
    Padding.Right = 16
    Padding.Bottom = 16
    Variant = cvPage
    TabOrder = 0
    object UpdateCard: TRhemCard
      Left = 16
      Top = 16
      Width = 528
      Height = 448
      Align = alClient
      Padding.Left = 20
      Padding.Top = 20
      Padding.Right = 20
      Padding.Bottom = 16
      Title = 'H'#225' uma nova vers'#227'o'
      TitleIcon = 'info'
      Description = 'Veja o que mudou antes de atualizar.'
      Variant = cvElevated
      TabOrder = 0
      object LabelVersion: TLabel
        Left = 20
        Top = 72
        Width = 488
        Height = 28
        Align = alTop
        AutoSize = False
        Layout = tlCenter
      end
      object MemoNotes: TMemo
        AlignWithMargins = True
        Left = 20
        Top = 108
        Width = 488
        Height = 208
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 8
        Align = alClient
        ReadOnly = True
        ScrollBars = ssVertical
        TabOrder = 0
      end
      object LabelHint: TLabel
        Left = 20
        Top = 324
        Width = 488
        Height = 36
        Align = alBottom
        AutoSize = False
        Layout = tlCenter
        WordWrap = True
      end
      object Actions: TRhemCard
        AlignWithMargins = True
        Left = 20
        Top = 368
        Width = 488
        Height = 64
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 0
        Align = alBottom
        Padding.Left = 12
        Padding.Top = 12
        Padding.Right = 12
        Padding.Bottom = 12
        Variant = cvSubtle
        TabOrder = 1
        object ButtonUpdate: TRhemButton
          Left = 324
          Top = 4
          Width = 160
          Height = 40
          Align = alRight
          Kind = bkPrimary
          IconName = 'check'
          Caption = 'Atualizar agora'
          ModalResult = 1
          TabOrder = 1
        end
        object ButtonLater: TRhemButton
          AlignWithMargins = True
          Left = 152
          Top = 4
          Width = 160
          Height = 40
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 12
          Margins.Bottom = 0
          Align = alRight
          Kind = bkSecondary
          Cancel = True
          Caption = 'Atualizar depois'
          ModalResult = 2
          TabOrder = 0
        end
      end
    end
  end
end
