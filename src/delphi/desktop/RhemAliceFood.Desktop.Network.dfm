object NetworkForm: TNetworkForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Configurar celulares e tablets'
  ClientHeight = 720
  ClientWidth = 1000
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
    Width = 1000
    Height = 720
    Align = alClient
    Padding.Left = 24
    Padding.Top = 16
    Padding.Right = 24
    Padding.Bottom = 16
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
      Title = 'Configurar celulares e tablets'
      Description = 'Escaneie o QR no aparelho, conectado ao mesmo Wi-Fi. Diagn'#243'stico do servidor' +
        ' (HTTPS, certificado, firewall) nas op'#231#245'es secund'#225'rias.'
      Variant = cvTransparent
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
      object ButtonRefresh: TRhemButton
        Left = 1000
        Top = 0
        Width = 36
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        IconName = 'refresh'
        IconOnly = True
        Caption = 'Atualizar'
        Hint = 'Consultar o servidor de novo (F5)'
        OnClick = ButtonRefreshClick
      end
      object ButtonTest: TRhemButton
        Left = 2000
        Top = 0
        Width = 140
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'shield'
        Caption = 'Testar HTTPS'
        Hint = 'Abre o endere'#231'o escolhido a partir deste computador, validando o certificado'
        OnClick = ButtonTestClick
      end
      object ButtonCopy: TRhemButton
        Left = 3000
        Top = 0
        Width = 160
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'tablet'
        Caption = 'Copiar endere'#231'o'
        Hint = 'Copiar o endere'#231'o dos tablets para a '#225'rea de transfer'#234'ncia'
        OnClick = ButtonCopyClick
      end
      object ButtonClose: TRhemButton
        Left = 4000
        Top = 0
        Width = 110
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkPrimary
        IconName = 'check'
        Caption = 'Fechar'
        ModalResult = 2
      end
    end
    object QrCard: TRhemCard
      Left = 2000
      Top = 2000
      Width = 300
      Height = 400
      Align = alRight
      AlignWithMargins = True
      Margins.Left = 16
      Margins.Top = 0
      Margins.Right = 0
      Margins.Bottom = 0
      Padding.Left = 16
      Padding.Top = 16
      Padding.Right = 16
      Padding.Bottom = 16
      Variant = cvSubtle
      object TabQr: TRhemTabBar
        Left = 0
        Top = 0
        Width = 268
        Height = 36
        Align = alTop
        Tabs.Strings = (
            'Configurar aparelho'
            'Certificado (avan'#231'ado)')
        Style = tsSegmented
        OnChange = TabQrChange
      end
      object ImageQr: TImage
        Left = 0
        Top = 1000
        Width = 268
        Height = 220
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 12
        Margins.Right = 0
        Margins.Bottom = 8
        Center = True
        Proportional = True
        Stretch = True
      end
      object LabelQr: TLabel
        Left = 0
        Top = 2000
        Width = 268
        Height = 80
        Align = alClient
        AutoSize = False
        WordWrap = True
      end
    end
    object FieldAddress: TRhemFormField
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
      Caption = 'Endere'#231'o dos tablets (escolha o que os tablets alcan'#231'am na rede)'
      object ComboAddress: TComboBox
        Left = 0
        Top = 27
        Width = 300
        Height = 25
        Style = csDropDownList
        OnChange = ComboAddressChange
      end
    end
    object LabelIssues: TLabel
      Left = 0
      Top = 4000
      Width = 300
      Height = 64
      Align = alBottom
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 8
      Margins.Right = 0
      Margins.Bottom = 0
      AutoSize = False
      WordWrap = True
    end
    object GridStatus: TRhemDataGrid
      Left = 0
      Top = 3000
      Width = 300
      Height = 200
      Align = alClient
      Header.AutoSizeIndex = 2
      Header.Height = 36
      Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
      KeyField = 'id'
      EmptyTitle = 'Sem diagn'#243'stico'
      EmptyDescription = 'Atualize para consultar o servidor.'
      OnGetCellTone = GridStatusGetCellTone
      Header.Columns = <
        item
          Position = 0
          Text = 'Item'
          Width = 170
          FieldName = 'item'
        end
        item
          Position = 1
          Text = 'Situa'#231#227'o'
          Width = 140
          FieldName = 'status_label'
          Kind = ckStatus
        end
        item
          Position = 2
          Text = 'Detalhe'
          Width = 260
          FieldName = 'detail'
        end>
    end
  end
end
