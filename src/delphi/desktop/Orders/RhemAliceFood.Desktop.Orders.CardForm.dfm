object CardForm: TCardForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Maquininha'
  ClientHeight = 600
  ClientWidth = 760
  Color = clBtnFace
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
    Padding.Top = 16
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
      Title = 'Cobran'#231'as na maquininha'
      Description = 'Fechar esta janela n'#227'o cancela a cobran'#231'a.'
      Variant = cvTransparent
    end
    object ChargeCard: TRhemCard
      Left = 0
      Top = 2000
      Width = 300
      Height = 300
      Align = alTop
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 0
      Margins.Right = 0
      Margins.Bottom = 12
      Padding.Left = 16
      Padding.Top = 12
      Padding.Right = 16
      Padding.Bottom = 12
      object FieldTerminal: TRhemFormField
        Left = 0
        Top = 1000
        Width = 200
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'Maquininha'
        object ComboTerminal: TComboBox
          Left = 0
          Top = 27
          Width = 300
          Height = 25
          Style = csDropDownList
          TabOrder = 0
        end
      end
      object FieldAmount: TRhemFormField
        Left = 0
        Top = 2000
        Width = 200
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'Valor (R$)'
        Required = True
        object EditAmount: TEdit
          Left = 12
          Top = 31
          Width = 176
          Height = 21
          MaxLength = 15
          TabOrder = 0
        end
      end
      object ButtonCharge: TRhemButton
        Left = 0
        Top = 3000
        Width = 200
        Height = 36
        Align = alBottom
        Kind = bkPrimary
        IconName = 'ticket'
        Caption = 'Cobrar na maquininha'
        OnClick = ButtonChargeClick
      end
      object ButtonManual: TRhemButton
        Left = 0
        Top = 2900
        Width = 200
        Height = 36
        Align = alBottom
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Kind = bkGhost
        Caption = 'Lan'#231'ar sem a maquininha'
        Visible = False
        OnClick = ButtonManualClick
      end
      object FieldInstallments: TRhemFormField
        Left = 0
        Top = 2500
        Width = 200
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'Parcelas'
        object ComboInstallments: TComboBox
          Left = 0
          Top = 27
          Width = 140
          Height = 25
          Style = csDropDownList
          TabOrder = 0
        end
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
        Kind = bkGhost
        IconName = 'arrow-left'
        Caption = 'Voltar'
        Hint = 'Voltar sem cancelar a cobran'#231'a (Esc)'
        ModalResult = 2
      end
    end
    object ActionsCard: TRhemCard
      Left = 0
      Top = 4000
      Width = 300
      Height = 36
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
      object ButtonSync: TRhemButton
        Left = 1000
        Top = 0
        Width = 130
        Height = 36
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        Caption = 'Consultar'
        OnClick = ButtonCommandClick
      end
      object ButtonCancelCharge: TRhemButton
        Tag = 1
        Left = 2000
        Top = 0
        Width = 170
        Height = 36
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        IconName = 'x'
        Caption = 'Cancelar cobran'#231'a'
        OnClick = ButtonCommandClick
      end
      object ButtonRecord: TRhemButton
        Tag = 2
        Left = 3000
        Top = 0
        Width = 190
        Height = 36
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        IconName = 'check'
        Caption = 'Lan'#231'ar no meu caixa'
        OnClick = ButtonCommandClick
      end
      object ButtonRefund: TRhemButton
        Tag = 3
        Left = 4000
        Top = 0
        Width = 130
        Height = 36
        Align = alRight
        Kind = bkGhost
        Caption = 'Estornar'
        OnClick = ButtonCommandClick
      end
    end
    object ListCard: TRhemCard
      Left = 0
      Top = 3000
      Width = 300
      Height = 40
      Align = alClient
      Padding.Left = 1
      Padding.Top = 0
      Padding.Right = 1
      Padding.Bottom = 1
      Title = 'Cobran'#231'as deste pedido'
      TitleIcon = 'list'
      object GridCharges: TRhemDataGrid
        Left = 0
        Top = 0
        Width = 300
        Height = 200
        Align = alClient
        Header.AutoSizeIndex = 2
        Header.Height = 36
        Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
        KeyField = 'id'
        Dense = True
        EmptyTitle = 'Nenhuma cobran'#231'a'
        EmptyDescription = ''
        Header.Columns = <
          item
            Position = 0
            Text = 'Forma'
            Width = 180
            FieldName = 'method_description'
            SecondaryField = 'terminal_name'
            Kind = ckTwoLine
          end
          item
            Alignment = taRightJustify
            Position = 1
            Text = 'Valor'
            Width = 90
            FieldName = 'amount_cents'
            Kind = ckMoney
          end
          item
            Position = 2
            Text = 'Situa'#231#227'o'
            Width = 400
            FieldName = 'status_label'
          end>
      end
    end
  end
  object PollTimer: TTimer
    Enabled = False
    Interval = 2500
    OnTimer = PollTimerTimer
    Left = 8
    Top = 8
  end
end
