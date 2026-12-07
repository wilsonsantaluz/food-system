object CustomersFrame: TCustomersFrame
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
      Left = 24
      Top = 16
      Width = 1072
      Height = 64
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Clientes'
      Description = 'Cadastro da empresa compartilhado pelas filiais. CPF/CNPJ '#233' opcional e '#250'nico.'
      Variant = cvTransparent
      TitleStyle = tsPage
      TitleInline = True
      TabOrder = 0
      object ButtonHeaderNew: TRhemButton
        Left = 900
        Top = 10
        Width = 172
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 10
        Margins.Right = 0
        Margins.Bottom = 10
        Kind = bkPrimary
        IconName = 'plus'
        Caption = 'Novo cliente'
        Hint = 'Criar um novo cliente'
        TabOrder = 0
        OnClick = ButtonHeaderNewClick
      end
    end
    object ListArea: TRhemCard
      Left = 24
      Top = 80
      Width = 1072
      Height = 664
      Align = alClient
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvPage
      TabOrder = 1
      object Toolbar: TRhemCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 60
        Align = alTop
        Padding.Left = 0
        Padding.Top = 12
        Padding.Right = 0
        Padding.Bottom = 12
        Variant = cvTransparent
        TabOrder = 0
        object SearchCustomer: TRhemSearchBox
          Left = 0
          Top = 12
          Width = 320
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Top = 0
          Margins.Bottom = 0
          TextHint = 'Pesquisar por nome, CPF/CNPJ ou telefone...'
        end
        object StatusCustomer: TRhemTabBar
          Left = 332
          Top = 12
          Width = 210
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 12
          Margins.Top = 0
          Margins.Bottom = 0
          Tabs.Strings = (
              'Todos'
              'Ativos'
              'Inativos')
          Style = tsSegmented
        end
        object ButtonDelete: TRhemButton
          Left = 962
          Top = 12
          Width = 110
          Height = 36
          Align = alRight
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 0
          Kind = bkDangerGhost
          IconName = 'trash'
          Caption = 'Excluir'
          Hint = 'Excluir definitivamente o cliente selecionado'
          ShowHint = True
          TabOrder = 1
          OnClick = ButtonDeleteClick
        end
        object ButtonRefresh: TRhemButton
          Left = 918
          Top = 12
          Width = 36
          Height = 36
          Align = alRight
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 0
          IconName = 'refresh'
          IconOnly = True
          Caption = 'Atualizar lista'
          Hint = 'Recarregar a lista da API'
          ShowHint = True
          TabOrder = 2
          OnClick = ButtonRefreshClick
        end
      end
      object FooterBar: TRhemCard
        Left = 0
        Top = 636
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
          Width = 1072
          Height = 28
          Align = alClient
          AutoSize = False
          Caption = 'Entre no sistema para consultar os clientes.'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -11
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          EllipsisPosition = epEndEllipsis
          Layout = tlCenter
        end
      end
      object PagerCustomer: TRhemPagination
        Left = 0
        Top = 588
        Width = 1072
        Height = 48
        Align = alBottom
      end
      object GridCustomer: TRhemDataGrid
        Left = 0
        Top = 60
        Width = 1072
        Height = 528
        Align = alClient
        Header.AutoSizeIndex = 0
        Header.Height = 42
        Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
        SearchBox = SearchCustomer
        StatusTabs = StatusCustomer
        Pagination = PagerCustomer
        KeyField = 'id'
        StatusField = 'active'
        EmptyTitle = 'Nenhum cliente cadastrado'
        EmptyDescription = 'Crie o primeiro cliente ou ajuste a pesquisa.'
        TabOrder = 2
        OnRowActivate = GridRowActivate
        Header.Columns = <
          item
            Position = 0
            Text = 'Nome'
            Width = 280
            FieldName = 'name'
            MinWidth = 160
          end
          item
            Position = 1
            Text = 'CPF/CNPJ'
            Width = 160
            FieldName = 'document'
          end
          item
            Position = 2
            Text = 'Telefone'
            Width = 150
            FieldName = 'phone'
          end
          item
            Position = 3
            Text = 'Limite de fiado'
            Width = 140
            FieldName = 'credit_limit_cents'
            Kind = ckMoney
          end
          item
            Position = 4
            Text = 'Situa'#231#227'o'
            Width = 110
            FieldName = 'active'
            Kind = ckStatus
          end>
      end
    end
    object Editor: TRhemCard
      Left = 24
      Top = 80
      Width = 1072
      Height = 664
      Align = alClient
      Padding.Left = 20
      Padding.Top = 20
      Padding.Right = 20
      Padding.Bottom = 16
      Title = 'Novo cliente'
      Description = 'Preencha os dados e clique em Salvar.'
      Variant = cvCard
      Visible = False
      TabOrder = 2
      object EditorActions: TRhemCard
        Left = 20
        Top = 580
        Width = 1032
        Height = 48
        Align = alBottom
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 0
        Padding.Left = 12
        Padding.Top = 4
        Padding.Right = 12
        Padding.Bottom = 4
        Variant = cvSubtle
        TabOrder = 10
        object ButtonSave: TRhemButton
          Left = 900
          Top = 4
          Width = 132
          Height = 40
          Align = alRight
          Kind = bkPrimary
          IconName = 'save'
          Caption = 'Salvar'
          Enabled = False
          Hint = 'Gravar o cliente na API'
          ShowHint = True
          TabOrder = 1
          OnClick = ButtonSaveClick
        end
        object ButtonCancel: TRhemButton
          Left = 760
          Top = 4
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
          Enabled = False
          Hint = 'Descartar as altera'#231#245'es e voltar '#224' consulta'
          ShowHint = True
          TabOrder = 0
          OnClick = ButtonCancelClick
        end
        object LabelEditorMessage: TLabel
          Left = 0
          Top = 4
          Width = 740
          Height = 40
          Align = alClient
          AutoSize = False
          Caption = 'Preencha os dados e clique em Salvar.'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -11
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          Layout = tlCenter
          WordWrap = True
        end
      end
      object EditorColumns: TRhemCard
        Left = 20
        Top = 84
        Width = 1032
        Height = 488
        Align = alClient
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        TabOrder = 0
        object PersonalColumn: TRhemCard
          Left = 0
          Top = 0
          Width = 430
          Height = 461
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 16
          Margins.Bottom = 0
          Padding.Left = 0
          Padding.Top = 0
          Padding.Right = 0
          Padding.Bottom = 0
          Variant = cvTransparent
          TabOrder = 0
          object PersonalCard: TRhemCard
            Left = 0
            Top = 0
            Width = 414
            Height = 321
            Align = alTop
            Padding.Left = 16
            Padding.Top = 0
            Padding.Right = 16
            Padding.Bottom = 12
            Title = 'Dados do cliente'
            Variant = cvSubtle
            TabOrder = 0
            object FieldName: TRhemFormField
              Left = 16
              Top = 44
              Width = 382
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Caption = 'Nome'
              Required = True
              TabOrder = 0
              object EditName: TEdit
                Left = 12
                Top = 31
                Width = 358
                Height = 25
                MaxLength = 160
                TabOrder = 0
                TextHint = 'Nome do cliente'
                OnChange = EditorChanged
              end
            end
            object DocumentRow: TRhemCard
              Left = 16
              Top = 110
              Width = 382
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Padding.Left = 0
              Padding.Top = 0
              Padding.Right = 0
              Padding.Bottom = 0
              Variant = cvTransparent
              TabOrder = 1
              object FieldDocument: TRhemFormField
                Left = 0
                Top = 0
                Width = 190
                Height = 58
                Align = alLeft
                AlignWithMargins = True
                Margins.Right = 8
                Caption = 'CPF/CNPJ (opcional)'
                TabOrder = 0
                object EditDocument: TEdit
                  Left = 12
                  Top = 31
                  Width = 166
                  Height = 25
                  MaxLength = 18
                  TabOrder = 0
                  TextHint = 'Somente n'#250'meros'
                  OnExit = EditDocumentExit
                  OnChange = EditorChanged
                end
              end
              object FieldEmail: TRhemFormField
                Left = 198
                Top = 0
                Width = 184
                Height = 58
                Align = alClient
                Caption = 'E-mail'
                TabOrder = 1
                object EditEmail: TEdit
                  Left = 12
                  Top = 31
                  Width = 160
                  Height = 25
                  MaxLength = 120
                  TabOrder = 0
                  OnChange = EditorChanged
                end
              end
            end
            object PhoneRow: TRhemCard
              Left = 16
              Top = 176
              Width = 382
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Padding.Left = 0
              Padding.Top = 0
              Padding.Right = 0
              Padding.Bottom = 0
              Variant = cvTransparent
              TabOrder = 2
              object FieldPhone: TRhemFormField
                Left = 0
                Top = 0
                Width = 186
                Height = 58
                Align = alLeft
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 8
                Margins.Bottom = 0
                Caption = 'Telefone'
                TabOrder = 0
                object EditPhone: TEdit
                  Left = 12
                  Top = 31
                  Width = 162
                  Height = 25
                  MaxLength = 16
                  TabOrder = 0
                  OnExit = EditPhoneExit
                  OnChange = EditorChanged
                end
              end
              object FieldPhone2: TRhemFormField
                Left = 194
                Top = 0
                Width = 188
                Height = 58
                Align = alClient
                Caption = 'Telefone 2'
                TabOrder = 1
                object EditPhone2: TEdit
                  Left = 12
                  Top = 31
                  Width = 164
                  Height = 25
                  MaxLength = 16
                  TabOrder = 0
                  OnExit = EditPhoneExit
                  OnChange = EditorChanged
                end
              end
            end
            object CreditRow: TRhemCard
              Left = 16
              Top = 242
              Width = 382
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 0
              Padding.Left = 0
              Padding.Top = 0
              Padding.Right = 0
              Padding.Bottom = 0
              Variant = cvTransparent
              TabOrder = 3
              object CheckActive: TCheckBox
                Left = 232
                Top = 27
                Width = 150
                Height = 24
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Caption = 'Cliente ativo'
                TabOrder = 1
                OnClick = EditorChanged
              end
              object FieldCredit: TRhemFormField
                Left = 0
                Top = 0
                Width = 224
                Height = 58
                Align = alClient
                Caption = 'Limite de fiado (R$; 0 bloqueia)'
                TabOrder = 0
                object EditCredit: TEdit
                  Left = 12
                  Top = 31
                  Width = 200
                  Height = 25
                  TabOrder = 0
                  TextHint = '0,00'
                  OnChange = EditorChanged
                end
              end
            end
          end
        end
        object AddressCard: TRhemCard
          Left = 446
          Top = 0
          Width = 586
          Height = 488
          Align = alClient
          Padding.Left = 16
          Padding.Top = 0
          Padding.Right = 16
          Padding.Bottom = 12
          Title = 'Endere'#231'os'
          Variant = cvSubtle
          TabOrder = 1
          object AddressRow1: TRhemCard
            Left = 16
            Top = 64
            Width = 554
            Height = 58
            Align = alTop
            Margins.Left = 0
            Margins.Top = 0
            Margins.Right = 0
            Margins.Bottom = 0
            Padding.Left = 0
            Padding.Top = 0
            Padding.Right = 0
            Padding.Bottom = 0
            Variant = cvTransparent
            TabOrder = 0
            object FieldZip: TRhemFormField
              Left = 0
              Top = 0
              Width = 140
              Height = 58
              Align = alLeft
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 8
              Margins.Bottom = 0
              Caption = 'CEP'
              TabOrder = 0
              object EditZip: TEdit
                Left = 12
                Top = 31
                Width = 116
                Height = 25
                MaxLength = 9
                TabOrder = 0
                TextHint = '00000-000'
              end
            end
            object FieldNumber: TRhemFormField
              Left = 454
              Top = 0
              Width = 100
              Height = 58
              Align = alRight
              AlignWithMargins = True
              Margins.Left = 8
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 0
              Caption = 'N'#250'mero'
              TabOrder = 1
              object EditNumber: TEdit
                Left = 12
                Top = 31
                Width = 76
                Height = 25
                MaxLength = 10
                TabOrder = 0
              end
            end
            object FieldStreet: TRhemFormField
              Left = 148
              Top = 0
              Width = 298
              Height = 58
              Align = alClient
              Caption = 'Rua/avenida'
              Required = True
              TabOrder = 2
              object EditStreet: TEdit
                Left = 12
                Top = 31
                Width = 274
                Height = 25
                MaxLength = 120
                TabOrder = 0
              end
            end
          end
          object AddressRow2: TRhemCard
            Left = 16
            Top = 122
            Width = 554
            Height = 58
            Align = alTop
            Padding.Left = 0
            Padding.Top = 0
            Padding.Right = 0
            Padding.Bottom = 0
            Variant = cvTransparent
            TabOrder = 1
            object FieldDistrict: TRhemFormField
              Left = 0
              Top = 0
              Width = 190
              Height = 58
              Align = alLeft
              AlignWithMargins = True
              Margins.Right = 8
              Caption = 'Bairro'
              TabOrder = 0
              object EditDistrict: TEdit
                Left = 12
                Top = 31
                Width = 166
                Height = 25
                MaxLength = 60
                TabOrder = 0
              end
            end
            object FieldState: TRhemFormField
              Left = 464
              Top = 0
              Width = 90
              Height = 58
              Align = alRight
              AlignWithMargins = True
              Margins.Left = 8
              Caption = 'UF'
              Required = True
              TabOrder = 2
              object ComboState: TComboBox
                Left = 0
                Top = 27
                Width = 90
                Height = 25
                Style = csDropDownList
                TabOrder = 0
              end
            end
            object FieldCity: TRhemFormField
              Left = 198
              Top = 0
              Width = 258
              Height = 58
              Align = alClient
              Caption = 'Cidade'
              Required = True
              TabOrder = 1
              object EditCity: TEdit
                Left = 12
                Top = 31
                Width = 234
                Height = 25
                MaxLength = 60
                TabOrder = 0
              end
            end
          end
          object AddressRow3: TRhemCard
            Left = 16
            Top = 180
            Width = 554
            Height = 58
            Align = alTop
            Padding.Left = 0
            Padding.Top = 0
            Padding.Right = 0
            Padding.Bottom = 0
            Variant = cvTransparent
            TabOrder = 2
            object FieldComplement: TRhemFormField
              Left = 0
              Top = 0
              Width = 180
              Height = 58
              Align = alLeft
              AlignWithMargins = True
              Margins.Right = 8
              Caption = 'Complemento'
              TabOrder = 0
              object EditComplement: TEdit
                Left = 12
                Top = 31
                Width = 156
                Height = 25
                MaxLength = 60
                TabOrder = 0
              end
            end
            object CheckPrimary: TCheckBox
              Left = 404
              Top = 31
              Width = 150
              Height = 24
              Align = alRight
              AlignWithMargins = True
              Margins.Left = 8
              Caption = 'Endere'#231'o principal'
              TabOrder = 2
            end
            object FieldReference: TRhemFormField
              Left = 188
              Top = 0
              Width = 208
              Height = 58
              Align = alClient
              Caption = 'Refer'#234'ncia'
              TabOrder = 1
              object EditReference: TEdit
                Left = 12
                Top = 31
                Width = 184
                Height = 25
                MaxLength = 120
                TabOrder = 0
              end
            end
          end
          object AddressActions: TRhemCard
            Left = 16
            Top = 238
            Width = 554
            Height = 40
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 8
            Margins.Right = 0
            Margins.Bottom = 0
            Padding.Left = 12
            Padding.Top = 4
            Padding.Right = 12
            Padding.Bottom = 4
            Variant = cvSubtle
            TabOrder = 3
            object ButtonAddressNew: TRhemButton
              Left = 0
              Top = 4
              Width = 140
              Height = 32
              Align = alLeft
              Size = bsSmall
              IconName = 'plus'
              Caption = 'Novo endere'#231'o'
              Hint = 'Limpar os campos para incluir um novo endere'#231'o'
              ShowHint = True
              TabOrder = 0
              OnClick = ButtonAddressNewClick
            end
            object ButtonAddressRemove: TRhemButton
              Left = 414
              Top = 4
              Width = 140
              Height = 32
              Align = alRight
              AlignWithMargins = True
              Margins.Left = 8
              Size = bsSmall
              Kind = bkDangerGhost
              IconName = 'trash'
              Caption = 'Remover'
              Hint = 'Remover o endere'#231'o selecionado'
              ShowHint = True
              TabOrder = 2
              OnClick = ButtonAddressRemoveClick
            end
            object ButtonAddressSave: TRhemButton
              Left = 266
              Top = 4
              Width = 140
              Height = 32
              Align = alRight
              AlignWithMargins = True
              Margins.Left = 8
              Size = bsSmall
              Kind = bkSecondary
              IconName = 'save'
              Caption = 'Salvar endere'#231'o'
              Hint = 'Gravar o endere'#231'o na API'
              ShowHint = True
              TabOrder = 1
              OnClick = ButtonAddressSaveClick
            end
          end
          object LabelAddressMessage: TLabel
            Left = 16
            Top = 278
            Width = 554
            Height = 24
            Align = alTop
            AutoSize = False
            Caption = 'Salve o cliente antes de incluir endere'#231'os.'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -11
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            Layout = tlCenter
          end
          object GridAddress: TRhemDataGrid
            Left = 16
            Top = 302
            Width = 554
            Height = 174
            Align = alClient
            Header.AutoSizeIndex = 0
            Header.Height = 36
            Header.Options = [hoAutoResize, hoColumnResize, hoHotTrack, hoOwnerDraw, hoVisible]
            KeyField = 'id'
            StatusField = 'is_primary'
            Dense = True
            EmptyTitle = 'Sem endere'#231'os'
            EmptyDescription = 'Inclua o primeiro endere'#231'o do cliente.'
            TabOrder = 4
            OnSelectionChanged = AddressSelectionChanged
            Header.Columns = <
              item
                Position = 0
                Text = 'Rua'
                Width = 230
                FieldName = 'street'
              end
              item
                Position = 1
                Text = 'N'#186
                Width = 60
                FieldName = 'number'
              end
              item
                Position = 2
                Text = 'Cidade'
                Width = 150
                FieldName = 'city'
              end
              item
                Position = 3
                Text = 'UF'
                Width = 50
                FieldName = 'state'
              end
              item
                Position = 4
                Text = 'Principal'
                Width = 90
                FieldName = 'is_primary'
                Kind = ckStatus
                TrueText = 'Principal'
                FalseText = ''
              end>
          end
        end
      end
    end
  end
end
