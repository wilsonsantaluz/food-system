object SupportFrame: TSupportFrame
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
      Title = 'Suporte'
      Description = 'Abra um chamado e acompanhe a resposta por aqui.'
      Variant = cvTransparent
      TitleStyle = tsPage
      TitleInline = True
      TabOrder = 0
      object ButtonView: TRhemButton
        Left = 700
        Top = 0
        Width = 130
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 8
        Kind = bkGhost
        Caption = 'Ver chamado'
        OnClick = ButtonViewClick
      end
      object ButtonNew: TRhemButton
        Left = 840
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
        Caption = 'Novo chamado'
        OnClick = ButtonNewClick
      end
      object ButtonRefresh: TRhemButton
        Left = 1030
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
        Hint = 'Consultar respostas do suporte'
        OnClick = ButtonRefreshClick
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
      TabOrder = 4
      object LabelMessage: TLabel
        Left = 0
        Top = 0
        Width = 1072
        Height = 28
        Align = alClient
        AutoSize = False
        EllipsisPosition = epEndEllipsis
        Layout = tlCenter
      end
    end
    object ListCard: TRhemCard
      Left = 0
      Top = 72
      Width = 1072
      Height = 652
      Align = alClient
      Padding.Left = 16
      Padding.Top = 12
      Padding.Right = 16
      Padding.Bottom = 12
      Title = 'Chamados'
      Description = 'Clique duas vezes para ver a conversa.'
      TabOrder = 1
      object GridTickets: TRhemDataGrid
        Left = 0
        Top = 0
        Width = 1072
        Height = 652
        Align = alClient
        Header.AutoSizeIndex = 1
        Header.Height = 40
        Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
        MultiSelect = False
        EmptyTitle = 'Nenhum chamado'
        EmptyDescription = 'Use "Novo chamado" para falar com o suporte.'
        TabOrder = 0
        OnRowActivate = GridTicketsRowActivate
        Header.Columns = <
          item
            Position = 0
            Text = 'N'#250'mero'
            Width = 80
            FieldName = 'id'
          end
          item
            Position = 1
            Text = 'Assunto'
            Width = 460
            FieldName = 'title'
          end
          item
            Position = 2
            Text = 'Situa'#231#227'o'
            Width = 120
            FieldName = 'status_label'
          end
          item
            Position = 3
            Text = 'Aberto por'
            Width = 180
            FieldName = 'author'
          end
          item
            Position = 4
            Text = 'Atualizado'
            Width = 150
            FieldName = 'updated'
          end>
      end
    end
    object EditorCard: TRhemCard
      Left = 0
      Top = 72
      Width = 1072
      Height = 652
      Align = alClient
      Padding.Left = 16
      Padding.Top = 12
      Padding.Right = 16
      Padding.Bottom = 12
      Title = 'Novo chamado'
      Description = 'Conte o que voc'#234' estava fazendo e o que aconteceu.'
      Visible = False
      TabOrder = 2
      object FieldTitle: TRhemFormField
        Left = 16
        Top = 76
        Width = 620
        Height = 58
        Caption = 'Assunto'
        TabOrder = 0
        object EditTitle: TEdit
          Left = 0
          Top = 27
          Width = 600
          Height = 25
          MaxLength = 120
          TabOrder = 0
        end
      end
      object FieldContact: TRhemFormField
        Left = 656
        Top = 76
        Width = 300
        Height = 58
        Caption = 'WhatsApp para contato'
        TabOrder = 1
        object EditContact: TEdit
          Left = 0
          Top = 27
          Width = 280
          Height = 25
          MaxLength = 80
          TabOrder = 0
        end
      end
      object FieldDescription: TRhemFormField
        Left = 16
        Top = 146
        Width = 940
        Height = 180
        Caption = 'O que aconteceu'
        TabOrder = 2
        object MemoDescription: TMemo
          Left = 0
          Top = 27
          Width = 920
          Height = 147
          MaxLength = 8000
          ScrollBars = ssVertical
          TabOrder = 0
        end
      end
      object ButtonAttach: TRhemButton
        Left = 16
        Top = 342
        Width = 160
        Height = 36
        Kind = bkGhost
        Caption = 'Anexar arquivo'
        OnClick = ButtonAttachClick
      end
      object ButtonPaste: TRhemButton
        Left = 188
        Top = 342
        Width = 150
        Height = 36
        Kind = bkGhost
        Caption = 'Colar print'
        OnClick = ButtonPasteClick
      end
      object ButtonRemove: TRhemButton
        Left = 350
        Top = 342
        Width = 160
        Height = 36
        Kind = bkGhost
        Caption = 'Remover anexo'
        OnClick = ButtonRemoveClick
      end
      object ListFiles: TListBox
        Left = 16
        Top = 390
        Width = 620
        Height = 90
        ItemHeight = 17
        TabOrder = 3
      end
      object CheckLogs: TCheckBox
        Left = 16
        Top = 494
        Width = 620
        Height = 24
        Caption = 'Enviar os logs do sistema (ajuda a identificar o erro)'
        Checked = True
        State = cbChecked
        TabOrder = 4
      end
      object EditorActions: TRhemCard
        Left = 16
        Top = 600
        Width = 1040
        Height = 36
        Align = alBottom
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        TabOrder = 9
        object ButtonSend: TRhemButton
          Left = 0
          Top = 0
          Width = 170
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 12
          Margins.Bottom = 0
          Kind = bkPrimary
          Caption = 'Enviar chamado'
          OnClick = ButtonSendClick
        end
        object ButtonCancel: TRhemButton
          Left = 0
          Top = 0
          Width = 120
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 12
          Margins.Bottom = 0
          Kind = bkGhost
          Caption = 'Cancelar'
          OnClick = ButtonCancelClick
        end
      end
    end
    object ThreadCard: TRhemCard
      Left = 0
      Top = 72
      Width = 1072
      Height = 652
      Align = alClient
      Padding.Left = 16
      Padding.Top = 12
      Padding.Right = 16
      Padding.Bottom = 12
      Title = 'Chamado'
      Visible = False
      TabOrder = 3
      object MemoThread: TMemo
        Left = 16
        Top = 76
        Width = 940
        Height = 360
        ReadOnly = True
        ScrollBars = ssVertical
        TabOrder = 0
      end
      object FieldReply: TRhemFormField
        Left = 16
        Top = 450
        Width = 940
        Height = 110
        Caption = 'Sua mensagem'
        TabOrder = 1
        object MemoReply: TMemo
          Left = 0
          Top = 27
          Width = 920
          Height = 77
          MaxLength = 8000
          ScrollBars = ssVertical
          TabOrder = 0
        end
      end
      object ThreadActions: TRhemCard
        Left = 16
        Top = 600
        Width = 1040
        Height = 36
        Align = alBottom
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        TabOrder = 9
        object ButtonReply: TRhemButton
          Left = 0
          Top = 0
          Width = 170
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 12
          Margins.Bottom = 0
          Kind = bkPrimary
          Caption = 'Enviar mensagem'
          OnClick = ButtonReplyClick
        end
        object ButtonBack: TRhemButton
          Left = 0
          Top = 0
          Width = 120
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 12
          Margins.Bottom = 0
          Kind = bkGhost
          Caption = 'Voltar'
          OnClick = ButtonCancelClick
        end
      end
    end
  end
  object DialogFiles: TOpenDialog
    Filter = 'Imagens e logs|*.png;*.jpg;*.jpeg;*.log;*.txt;*.zip;*.pdf|Todos|*.*'
    Options = [ofHideReadOnly, ofAllowMultiSelect, ofFileMustExist, ofEnableSizing]
    Left = 40
    Top = 40
  end
end
