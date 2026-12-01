object ServiceRequestsForm: TServiceRequestsForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Chamados das mesas'
  ClientHeight = 520
  ClientWidth = 900
  Color = clBtnFace
  Constraints.MinHeight = 400
  Constraints.MinWidth = 720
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
      Title = 'Chamados das mesas'
      Description = 'Chamados dos tablets da filial.'
      Variant = cvTransparent
    end
    object GridRequests: TRhemDataGrid
      Left = 0
      Top = 0
      Width = 300
      Height = 200
      Align = alClient
      Header.AutoSizeIndex = 1
      Header.Height = 36
      Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
      KeyField = 'id'
      EmptyTitle = 'Nenhum chamado aberto'
      EmptyDescription = 'Quando uma mesa chamar o atendente ou pedir a conta pelo tablet, o chamado aparece aqui.'
      OnSelectionChanged = GridRequestsSelectionChanged
      Header.Columns = <
        item
          Position = 0
          Text = 'Hora'
          Width = 70
          FieldName = 'time_label'
        end
        item
          Position = 1
          Text = 'Mesa'
          Width = 220
          FieldName = 'table_label'
        end
        item
          Position = 2
          Text = 'Chamado'
          Width = 160
          FieldName = 'kind_label'
        end
        item
          Position = 3
          Text = 'Situa'#231#227'o'
          Width = 110
          FieldName = 'status_label'
        end
        item
          Alignment = taRightJustify
          Position = 4
          Text = 'Pedido'
          Width = 80
          FieldName = 'order_number'
          Kind = ckNumber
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
        Hint = 'Atualizar a lista (F5)'
        OnClick = ButtonRefreshClick
      end
      object ButtonAcknowledge: TRhemButton
        Left = 2000
        Top = 0
        Width = 150
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkPrimary
        IconName = 'check'
        Caption = 'Vi o chamado'
        Hint = 'Avisar a mesa que algu'#233'm est'#225' indo (Enter)'
        OnClick = ButtonAcknowledgeClick
      end
      object ButtonResolve: TRhemButton
        Left = 3000
        Top = 0
        Width = 130
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        IconName = 'check-mark'
        Caption = 'Resolver'
        Hint = 'Encerrar o chamado (F9)'
        OnClick = ButtonResolveClick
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
        Kind = bkGhost
        IconName = 'x'
        Caption = 'Fechar'
        ModalResult = 2
      end
    end
  end
  object TimerRefresh: TTimer
    Interval = 10000
    OnTimer = TimerRefreshTimer
    Left = 840
    Top = 16
  end
end
