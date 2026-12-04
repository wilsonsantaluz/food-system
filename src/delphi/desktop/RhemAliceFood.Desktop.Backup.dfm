object BackupFrame: TBackupFrame
  Left = 0
  Top = 0
  Width = 1120
  Height = 760
  TabOrder = 0
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 1120
    Height = 760
    Align = alClient
    Padding.Left = 24
    Padding.Top = 16
    Padding.Right = 24
    Padding.Bottom = 8
    Variant = cvPage
    TabOrder = 0
    object HeaderCard: TRhemCard
      Left = 0
      Top = 0
      Width = 1072
      Height = 72
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Backup'
      Description = 'C'#243'pia consistente do banco, imagens, configura'#231#227'o e segredos; o agendamento roda no servi'#231'o do Windows.'
      Variant = cvTransparent
      TitleStyle = tsPage
      TitleInline = True
      TabOrder = 0
      object ButtonEmail: TRhemButton
        Left = 600
        Top = 0
        Width = 110
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 8
        Kind = bkGhost
        IconName = 'bell'
        Caption = 'SMTP'
        Hint = 'Configurar o servidor de e-mail (SMTP) da empresa'
        OnClick = ButtonEmailClick
      end
      object ButtonRestore: TRhemButton
        Left = 700
        Top = 0
        Width = 150
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 8
        Kind = bkGhost
        IconName = 'download'
        Caption = 'Restaurar...'
        Hint = 'Validar um backup do hist'#243'rico e preparar a restaura'#231#227'o'
        OnClick = ButtonRestoreClick
      end
      object ButtonRun: TRhemButton
        Left = 800
        Top = 0
        Width = 170
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 8
        Kind = bkPrimary
        IconName = 'save'
        Caption = 'Fazer backup agora'
        Hint = 'Iniciar um backup completo em segundo plano'
        OnClick = ButtonRunClick
      end
      object ButtonRefresh: TRhemButton
        Left = 900
        Top = 0
        Width = 36
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 8
        IconName = 'refresh'
        IconOnly = True
        Caption = 'Atualizar'
        Hint = 'Consultar a configura'#231#227'o e o hist'#243'rico'
        OnClick = ButtonRefreshClick
      end
    end
    object SettingsCard: TRhemCard
      Left = 0
      Top = 72
      Width = 1072
      Height = 340
      Align = alTop
      Padding.Left = 16
      Padding.Top = 12
      Padding.Right = 16
      Padding.Bottom = 12
      Title = 'Agendamento'
      Description = 'O backup autom'#225'tico ' + #233' executado pelo servi'#231'o, mesmo com o Desktop fechado.'
      TabOrder = 1
      object CheckEnabled: TCheckBox
        Left = 16
        Top = 76
        Width = 360
        Height = 24
        Caption = 'Executar backups automaticamente'
        TabOrder = 0
      end
      object FieldDirectory: TRhemFormField
        Left = 16
        Top = 112
        Width = 620
        Height = 58
        Caption = 'Diret'#243'rio dos backups'
        TabOrder = 1
        object EditDirectory: TEdit
          Left = 0
          Top = 27
          Width = 600
          Height = 25
          TabOrder = 0
        end
      end
      object ButtonBrowse: TRhemButton
        Left = 656
        Top = 137
        Width = 110
        Height = 30
        Kind = bkGhost
        Size = bsSmall
        IconName = 'inbox'
        Caption = 'Escolher'
        Hint = 'Escolher a pasta onde os backups ser'#227'o gravados'
        OnClick = ButtonBrowseClick
      end
      object FieldFrequency: TRhemFormField
        Left = 16
        Top = 182
        Width = 170
        Height = 58
        Caption = 'Frequ'#234'ncia'
        TabOrder = 2
        object ComboFrequency: TComboBox
          Left = 0
          Top = 27
          Width = 160
          Height = 25
          Style = csDropDownList
          ItemIndex = 0
          TabOrder = 0
          Items.Strings = (
            'Di'#225'rio'
            'Semanal')
        end
      end
      object FieldTime: TRhemFormField
        Left = 206
        Top = 182
        Width = 120
        Height = 58
        Caption = 'Hor'#225'rio'
        TabOrder = 3
        object EditTime: TEdit
          Left = 0
          Top = 27
          Width = 100
          Height = 25
          TabOrder = 0
          Text = '02:00'
        end
      end
      object FieldWeekday: TRhemFormField
        Left = 346
        Top = 182
        Width = 180
        Height = 58
        Caption = 'Dia da semana'
        TabOrder = 4
        object ComboWeekday: TComboBox
          Left = 0
          Top = 27
          Width = 170
          Height = 25
          Style = csDropDownList
          ItemIndex = 0
          TabOrder = 0
          Items.Strings = (
            'Segunda-feira'
            'Ter'#231'a-feira'
            'Quarta-feira'
            'Quinta-feira'
            'Sexta-feira'
            'S'#225'bado'
            'Domingo')
        end
      end
      object FieldRetention: TRhemFormField
        Left = 546
        Top = 182
        Width = 150
        Height = 58
        Caption = 'Manter backups'
        TabOrder = 5
        object EditRetention: TEdit
          Left = 0
          Top = 27
          Width = 100
          Height = 25
          TabOrder = 0
          Text = '14'
        end
      end
      object CheckNotifyFailure: TCheckBox
        Left = 16
        Top = 252
        Width = 620
        Height = 24
        Caption = 'Enviar e-mail quando um backup falhar (requer SMTP configurado)'
        TabOrder = 6
      end
      object ButtonSave: TRhemButton
        Left = 16
        Top = 292
        Width = 190
        Height = 36
        Kind = bkPrimary
        IconName = 'save'
        Caption = 'Salvar configura'#231#227'o'
        Hint = 'Gravar o agendamento no servidor'
        OnClick = ButtonSaveClick
      end
    end
    object HistoryCard: TRhemCard
      Left = 0
      Top = 424
      Width = 1072
      Height = 292
      Align = alClient
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 12
      Margins.Right = 0
      Margins.Bottom = 0
      Padding.Left = 16
      Padding.Top = 12
      Padding.Right = 16
      Padding.Bottom = 12
      Title = 'Hist'#243'rico'
      Description = 'Mais recente primeiro. O tamanho inclui banco, imagens, configura'#231#227'o e segredos.'
      TabOrder = 2
      object GridHistory: TRhemDataGrid
        Left = 0
        Top = 0
        Width = 1072
        Height = 292
        Align = alClient
        Header.AutoSizeIndex = 4
        Header.Height = 40
        Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
        MultiSelect = False
        EmptyTitle = 'Nenhum backup ainda'
        EmptyDescription = 'Use "Fazer backup agora" ou agende uma execu'#231#227'o autom'#225'tica.'
        TabOrder = 0
        OnGetCellTone = GridHistoryGetCellTone
        Header.Columns = <
          item
            Position = 0
            Text = 'In'#237'cio'
            Width = 150
            FieldName = 'started_at'
          end
          item
            Position = 1
            Text = 'Situa'#231#227'o'
            Width = 110
            FieldName = 'status_label'
          end
          item
            Position = 2
            Text = 'Origem'
            Width = 100
            FieldName = 'trigger_label'
          end
          item
            Alignment = taRightJustify
            Position = 3
            Text = 'Tamanho'
            Width = 100
            FieldName = 'size_label'
          end
          item
            Position = 4
            Text = 'Mensagem'
            Width = 250
            FieldName = 'message'
          end
          item
            Position = 5
            Text = 'Pasta'
            Width = 320
            FieldName = 'folder'
          end>
      end
    end
    object FooterCard: TRhemCard
      Left = 0
      Top = 724
      Width = 1072
      Height = 28
      Align = alBottom
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      TabOrder = 3
      object LabelMessage: TLabel
        Left = 0
        Top = 0
        Width = 900
        Height = 28
        Align = alClient
        AutoSize = False
        Caption = 'Entre no sistema para configurar o backup.'
        EllipsisPosition = epEndEllipsis
        Layout = tlCenter
      end
      object ButtonOpenFolder: TRhemButton
        Left = 900
        Top = 0
        Width = 170
        Height = 28
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkGhost
        Size = bsSmall
        IconName = 'inbox'
        Caption = 'Abrir pasta'
        Hint = 'Abrir a pasta do backup selecionado'
        OnClick = ButtonOpenFolderClick
      end
    end
  end
  object TimerPoll: TTimer
    Interval = 3000
    OnTimer = TimerPollTimer
    Left = 40
    Top = 40
  end
end
