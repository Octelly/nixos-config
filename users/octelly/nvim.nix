{ pkgs, ... }:
{
  programs.nixvim =
    { lib, config, ... }:
    let
      inherit (lib.nixvim.lua) toLuaObject;
      inherit (lib.nixvim.utils) mkRaw;

      # FIXME: top bar config bad lol :) {{{
      globalFunctionPrefix = "topMenuCmd";
      menus = [
        {
          name = "󰈔 File";
          items = [
            {
              name = "󰈔 New buffer";
              cmd = "enew";
              rtxt = "enew";
            }
          ];
        }
        {
          name = "󰁨 LSP";
          items = [
            {
              name = "󰀦 Show diagnostic panel";
              cmd = "Trouble diagnostics";
            }
            { name = "separator"; }
            {
              name = "󰚔 Format buffer";
              cmd = mkRaw "vim.lsp.buf.format";
            }
          ];
        }
        {
          name = "󰈈 View";
          items = [
            {
              name = "󰋚 Notification history";
              cmd = "Fidget history";
            }
          ];
        }
      ];

      generateGlobalFunctionName = i: (globalFunctionPrefix + (builtins.toString i));

      menu_buttons = (
        lib.imap (i: x: {
          text = "%@v:lua.${generateGlobalFunctionName i}@ ${x.name} %T";
        }) menus
      );

      menu_cmds = (
        lib.imap (i: x: ''
          _G.${generateGlobalFunctionName i} = function(minwid, clicks, button, mods)
            return require('menu').open(${toLuaObject x.items}, {mouse = true})
          end
        '') menus
      );
      # }}}
    in
    {
      enable = true;
      defaultEditor = true;

      extraPlugins = with pkgs.vimPlugins; [
        sonokai # theme
        moonscript-vim # language support
        (pkgs.vimUtils.buildVimPlugin {
          # syncs terminal background with theme background (OSC11)
          # NOTE: does not change opacity on Wezterm
          pname = "bg.nvim";
          version = "2026-02-18";

          src = pkgs.fetchFromGitHub {
            owner = "typicode";
            repo = "bg.nvim";
            rev = "85da2c68409820466753b50c2e6f699517778a17";
            hash = "sha256-s9m5OgQpehrkIU6bWj70RDEqvSzlxzpih8sRuQrtdC0=";
          };
        })
        (pkgs.vimUtils.buildVimPlugin {
          # syntax highlight for jrnl.sh
          pname = "jrnl.vim";
          version = "2024-07-23";

          src = pkgs.fetchFromGitHub {
            owner = "wren";
            repo = "jrnl.vim";
            rev = "4cde7e66d19a7b0a0bb00e0ffc02f3ddb24519ac";
            hash = "sha256-XL+O/2j7rDNT4mylD8/vX2r/9RVoMRijmIPZaoiCqow=";
          };
        })
        (pkgs.vimUtils.buildVimPlugin {
          pname = "menu";
          version = "2025-06-01";

          src = pkgs.fetchFromGitHub {
            owner = "nvzone";
            repo = "menu";
            rev = "7a0a4a2896b715c066cfbe320bdc048091874cc6";
            hash = "sha256-4GfQ6Mo32rsoQAXKZF9Bpnm/sms2hfbrTldpLp5ySoY=";
          };

          dependencies = [
            (pkgs.vimUtils.buildVimPlugin {
              pname = "volt";
              version = "2026-10-26";

              src = pkgs.fetchFromGitHub {
                owner = "nvzone";
                repo = "volt";
                rev = "4351c5cd790a0d39491c4d5c75dd62d7db3d3414";
                hash = "sha256-WJWI8qwg3HN8QgOUsSyfoJYamf9dF0JvtcZhlA9c7ec=";
              };
            })
          ];

          nvimSkipModules = [
            # optional integration
            "menus.neo-tree"
            "menus.nvimtree"
          ];
        })
        (pkgs.vimUtils.buildVimPlugin {
          pname = "backend-wezterm";
          version = "2026-09-21";

          src = pkgs.fetchFromGitHub {
            owner = "smart-splits-nvim";
            repo = "backend-wezterm";
            rev = "ae840db696791f638c190c3e0534d2ddfcd5e6a7";
            hash = "sha256-9kDZAoYqQMtSGAE9w70UtkW/DLUmmwVAwCxDxk8om1E=";
          };

          dependencies = with pkgs.vimPlugins; [
            smart-splits-nvim
          ];
        })
      ];

      globals = {
        # Sonokai has multiple styles
        sonokai_style = "shusia";

        sonokai_enable_italic = true;

        # substitution live preview
        inccomand = "nosplit";

        # WARNING: blah blah this is experimental
        #          if you encounter issues, disable this
        cmdheight = 0;
      };

      colorscheme = "sonokai";

      highlightOverride = {
        CmpItemMenu.italic = true;

        # FIXME: incorrectly set jrnl highlights
        JrnlDate = {
          fg = "NONE";
          bg = "NONE";
          force = true;
        };
        JrnlEntryLine = {
          fg = "NONE";
          bg = "NONE";
          underline = false;
          bold = true;
          force = true;
        };
      };

      opts = {
        # relative line numbers
        number = true;
        relativenumber = true;

        # wrapped lines continue with same indentation on next line
        breakindent = true;

        # save undo history
        undofile = true;

        # case-insensitive search unless specified
        ignorecase = true;
        smartcase = true;

        # generally enables mouse stuff
        mouse = "a";

        # use system clipboard
        clipboard = "unnamedplus";

        # decrease update time
        updatetime = 250;

        # minimum margin lines around cursor
        scrolloff = 5;

        # mode is shown in lualine
        showmode = false;

        # linebreak so that words aren't split when wrapped
        linebreak = true;

        # visible whitespace characters
        list = true;
        listchars = {
          tab = "» ";
          trail = "·";
        };

        # what gets saved in a session
        sessionoptions = (
          builtins.concatStringsSep "," [
            "blank"
            "buffers"
            "curdir"
            "folds"
            "help"
            "tabpages"
            "winsize"
            "winpos"
            "terminal"
            "localoptions"
          ]
        );
      };

      extraConfigLua = ''
        -- font to be used in GUIs such as Neovide
        vim.o.guifont = "Maple Mono NF:h12"

        -- check if Neovide options are available
        if vim.g.neovide then
          vim.g.neovide_hide_mouse_when_typing = true
          vim.g.neovide_remember_window_size = true
          vim.g.neovide_cursor_animate_in_insert_mode = false
          vim.g.neovide_cursor_vfx_mode = "railgun"
        end

        vim.api.nvim_create_autocmd('FileType', {
          pattern = 'jrnl',
          callback = function ()
            vim.schedule(function ()
              require("zen-mode").open({
                window = {
                  width = 78,
                  options = {
                    signcolumn = "no",
                    number = false,
                    relativenumber = false,
                    cursorcolumn = false,
                    foldcolumn = "0"
                  }
                }
              })
              vim.o.foldenable = false
              vim.o.textwidth = 0
            end)
          end,
        })

        ${(builtins.concatStringsSep "\n" menu_cmds)}
      '';

      # https://editorconfig.org/
      editorconfig.enable = true;

      # see the built-in docs
      #   :help key-notation
      keymaps = [
        # exit terminal mode with 2x escape
        # (default keybind is something esoteric and weird)
        {
          key = "<Esc><Esc>";
          action = "<C-\\><C-n>";
          mode = "t";
        }

        # smart-splits
        # (see plugin explanation later in the config)
        {
          mode = "n";
          key = "<S-Left>";
          action = mkRaw "require('smart-splits').move_cursor_left";
          options.silent = true;
        }
        {
          mode = "n";
          key = "<S-Down>";
          action = mkRaw "require('smart-splits').move_cursor_down";
          options.silent = true;
        }
        {
          mode = "n";
          key = "<S-Up>";
          action = mkRaw "require('smart-splits').move_cursor_up";
          options.silent = true;
        }
        {
          mode = "n";
          key = "<S-Right>";
          action = mkRaw "require('smart-splits').move_cursor_right";
          options.silent = true;
        }

        {
          mode = "n";
          key = "<M-Left>";
          action = mkRaw "require('smart-splits').resize_left";
          options.silent = true;
        }
        {
          mode = "n";
          key = "<M-Down>";
          action = mkRaw "require('smart-splits').resize_down";
          options.silent = true;
        }
        {
          mode = "n";
          key = "<M-Up>";
          action = mkRaw "require('smart-splits').resize_up";
          options.silent = true;
        }
        {
          mode = "n";
          key = "<M-Right>";
          action = mkRaw "require('smart-splits').resize_right";
          options.silent = true;
        }

        # misc
        {
          mode = "n";
          key = "<C-B>";
          action = mkRaw "require('edgy').toggle";
        }
        {
          mode = [
            "n"
            "v"
          ];
          key = "<RightMouse>";
          action = mkRaw ''
            function()
              require('menu.utils').delete_old_menus()

              vim.cmd.exec '"normal! \\<RightMouse>"'

              local buf = vim.api.nvim_win_get_buf(vim.fn.getmousepos().winid)
              local options = vim.bo[buf].ft == "NvimTree" and "nvimtree" or "default"

              require("menu").open(options, { mouse = true })
            end
          '';
        }
      ];

      plugins = rec {

        lsp = {
          enable = true;
          servers = {
            # JSON
            jsonls.enable = true;

            # Nix
            nil_ls = {
              enable = true;
              extraOptions = {
                formatting.command = "${pkgs.nixpkgs-fmt}";
              };
            };

            # LUA
            #lua_ls.enable = true;
            emmylua_ls.enable = true;

            # Python
            #pyright.enable = true;
            ruff.enable = true;
            ty.enable = true;

            # Svelte
            svelte.enable = true;

            # JS/TS
            ts_ls.enable = true;

            # Docker
            docker_language_server.enable = true;

            # Typst
            tinymist.enable = true;
          };
        };

        # automatic session saving and loading, like VSCode and such
        auto-session = {
          enable = true;
          settings = {
            enabled = true;
            auto_create = true;
            auto_restore = true;
            auto_save = true;

            pre-restore-cmds =
              [ ]
              ++ lib.optional config.plugins.nvim-tree.enable (
                mkRaw "function() require('nvim-tree.api').tree.close() end"
              );

            post-restore-cmds =
              [ ]
              ++ lib.optional config.plugins.nvim-tree.enable (
                mkRaw "function() require('nvim-tree.api').tree.open() end"
              );

            no-restore-cmds =
              [ ]
              ++ lib.optional config.plugins.nvim-tree.enable (
                mkRaw "function() require('nvim-tree.api').tree.open() end"
              );
          };
        };

        # formatting provided by LSPs
        lsp-format.enable = true;

        # pictograms for LSP completions
        lspkind = {
          enable = true;
          cmp.enable = cmp.enable;
        };

        # Typst live preview
        typst-preview.enable = true;

        # better splits with support for wez, kitty, tmux
        smart-splits = {
          enable = true;
          settings.mux.backend = "smart-splits-backend-wezterm";
        };

        # used for JRNL.sh
        zen-mode.enable = true;

        # search for stuff
        telescope = {
          enable = true;
          extensions = {
            fzf-native.enable = true;
          };
          settings = {
            defaults = {
              mappings =
                let
                  openWithTrouble = mkRaw "require('trouble.sources.telescope').open";
                in
                {
                  i = {
                    "<c-t>" = lib.mkIf config.plugins.trouble.enable openWithTrouble;
                  };
                  n = {
                    "<c-t>" = lib.mkIf config.plugins.trouble.enable openWithTrouble;
                  };
                };
            };
          };
        };

        # pretty diagnostics, references, quickfixes, etc.
        trouble = {
          enable = true;

          settings = {
            open_no_results = true;
            warn_no_results = false;

            win = {
              # https://github.com/folke/trouble.nvim/blob/2013559c707ee997a205b29fb21cdde058bb9ad7/lua/trouble/view/window.lua#L4
              position = "left";
            };
          };
        };

        # sidebar management
        edgy = {
          enable = true;
          settings = {
            left = [
              {
                ft = "NvimTree";
                title = "Project files";
                pinned = true;
                open = "NvimTreeOpen";
              }
              {
                ft = "trouble";
                title = "LSP diagnostics";
                pinned = true;
                collapsed = true;
                open = "Trouble diagnostics open win.position=left";
              }
            ];
          };
        };

        # detect tab/spaces and width
        sleuth.enable = true;

        # better code understanding - code tree
        treesitter = {
          enable = true;

          highlight.enable = true;

          # renders extraConfigLua as LUA
          nixvimInjections = true;

          # use tresitter as fold method
          folding.enable = true;
        };

        # keep definition of nested functions and such pinned on top
        treesitter-context = {
          enable = true;
          settings = rec {
            max_lines = 6;
            min_window_height = 3 * max_lines;
          };
        };

        # smart rename + some extras
        treesitter-refactor = {
          # FIXME: uses a different treesitter version
          #enable = true;
          highlightDefinitions.enable = true;

          # bound to 'grr' by default
          smartRename.enable = true;
        };

        # colour preview
        colorizer = {
          enable = true;
          settings = {
            buftypes = [
              "!popup"
              "!prompt"
            ];
            user_default_options = {
              names = false;
              RGB = false;

              mode = "virtualtext";
              virtualtext = "󱓻";
              virtualtext_inline = mkRaw "'before'";
            };
          };
        };

        # see project directory (cd into project with :cd)
        nvim-tree = {
          enable = true;

          settings = {
            sync_root_with_cwd = true;

            # colours are enough imo
            renderer.icons.show.git = false;
          };
        };

        # see open buffers in a tab-like UI
        bufferline = {
          enable = true;
          settings.options = {
            separator_style = "slant";
            offsets = [
              {
                filetype = "NvimTree";
                text = "meow~ :3";
                highlight = "Directory";
                separator = true;
              }
            ];
            custom_areas.left = mkRaw "function() return ${toLuaObject menu_buttons} end";
          };
        };

        # add a scrollbar
        scrollview = {
          enable = true;
          settings.signs_on_startup = [ "all" ];
        };

        # icons provider for nvim-tree, trouble and other plugins
        web-devicons.enable = true;

        # a lua powered greeter like vim-startify / dashboard-nvim
        alpha = {
          enable = true;
          layout = [
            {
              type = "text";
              val = [
                "hello gays welcome to my nixvim config"
                ""
                "⠀⠀⠀⢰⠶⣄⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⣠⠶⠲⣄⠀"
                "⠀⠀⣠⡟⠀⠈⠙⢦⣄⠀⠀⠀⠀⠀⠀⠀⠀⠀⡶⣦⣀⠀⠀⠀⠀⠀⠀⠀⠀⣠⠾⠋⠁⠀⠀⢽⡄"
                "⠀⠀⡿⠀⠀⠀⠀⠀⠉⠷⣄⣀⣤⠤⠤⠤⠤⢤⣷⡀⠙⢷⡄⠀⠀⠀⠀⣠⠞⠉⠀⠀⠀⠀⠀⠈⡇"
                "⠀⢰⡇⠀⠀⠀⠀⠀⠀⠀⠉⠳⣄⠀⠀⠀⠀⠀⠈⠁⠀⠀⠹⣦⠀⣠⡞⠁⠀⠀⠀⠀⠀⠀⠀⠀⡗"
                "⠀⣾⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠃⠀⠀⠀⠀⠀⠀⠀⠀⠀⠘⣻⠇⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣏"
                "⠀⣿⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢠⡇"
                "⠀⡿⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣾⠂"
                "⠀⢿⠀⠀⠀⠀⣤⣤⣤⣀⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣀⣤⣤⣤⣤⣤⡀⠀⠀⠀⠀⠀⣸⠇⠀"
                "⠀⠘⣇⠀⠀⠀⠀⠉⠉⠛⠛⢿⣶⣦⠀⠀⠀⠀⠀⠀⢴⣾⣟⣛⡋⠋⠉⠉⠁⠀⠀⠀⠀⣴⠏⠀⠀"
                "⢀⣀⠙⢷⡄⠀⠀⣀⣤⣶⣾⠿⠋⠁⠀⢴⠶⠶⠄⠀⠀⠉⠙⠻⠿⣿⣷⣶⡄⠀⠀⡴⠾⠛⠛⣹⠇"
                "⢸⡍⠉⠉⠉⠀⠀⠈⠉⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⠀⠀⠀⠀⣬⠷⣆⣠⡤⠄⢀⣤⠞⠁⠀"
                "⠈⠻⣆⡀⠶⢻⣇⡴⠖⠀⠀⠀⣴⡀⣀⡴⠚⠳⠦⣤⣤⠾⠀⠀⠀⠀⠀⠘⠟⠋⠀⠀⠀⢻⣄⠀⠀"
                "⠀⠀⣼⠃⠀⠀⠉⠁⠀⠀⠀⠀⠈⠉⢻⡆⠀⠀⠀⠀⡇⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢻⠀⠀"
                "⠀⢠⡇⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣿⡀⠀⠀⢀⡇⠀⠀⠀⠀⠀⠀⠀⠀⣀⡿⠧⠿⠿⠟⠀⠀"
                "⠀⣾⡴⠖⠛⠳⢦⣿⣶⣄⣀⠀⠀⠀⠀⠘⢷⣀⠀⣸⠃⠀⠀⠀⣀⣀⣤⠶⠚⠉⠀⠀⠀⠀⠀⠀⠀"
                "⠀⠀⠀⠀⠀⠀⠀⠈⢷⡀⠈⠻⠦⠀⠀⠀⠀⠉⠉⠁⠀⠀⠀⠀⠹⣆⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀"
                "⠀⠀⠀⠀⠀⠀⠀⢀⡴⠟⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⢳⡄⠀⠀⠀⠀⠀⠀⠀⠀⠀"
                "⠀⠀⠀⠀⠀⠀⢠⡟⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠻⡄⠀⠀⠀⠀⠀⠀⠀⠀"
                "⠀⠀⠀⠀⠀⠀⠈⠉⠛⠛⢲⡗⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢻⡆⠀⠀⠀⠀⠀⠀⠀"
                "⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣸⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢸⡇⠀⠀⠀⠀⠀⠀⠀"
                "⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠙⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠋⠀⠀⠀⠀⠀⠀⠀"
                ""
                "this is a read-only buffer, sorry"
              ];
            }
          ];
        };

        # completions and integrations
        cmp = {
          enable = true;
          autoEnableSources = true;
          settings = {
            sources = [
              { name = "async_path"; }
              # { name = "emoji"; } # FIXME: allowUnfree doesn't work
              { name = "nvim_lsp"; }
              # { name = "nvim_lsp_document_symbol"; } # FIXME: allowUnfree doesn't work
              { name = "nvim_lsp_signature_help"; }
              { name = "treesitter"; }
            ];

            # NVChad coloured Atom-style
            formatting = {
              fields = [
                "kind"
                "abbr"
                "menu"
              ];
              format =
                let
                  skipFirst = num: string: (builtins.substring num (builtins.stringLength string) string);
                in
                lib.mkForce (
                  # disgusting hack
                  # moonscript will force the compiled function to be returned
                  # we just remove the first 7 chars: "return "
                  skipFirst 7 (
                    builtins.readFile (
                      pkgs.stdenv.mkDerivation {
                        name = "cmp-formatting-format";
                        src = ./cmp-formatting-format.moon;

                        dontUnpack = true;

                        nativeBuildInputs = with pkgs; [
                          luajitPackages.moonscript
                        ];

                        buildPhase = ''
                          moonc -o $out $src
                        '';
                      }
                    )
                  )
                );
            };
            window = {
              completion = {
                scrollbar = false;
                side_padding = 0;
                #winhighlight = "Normal:CmpPmenu,CursorLine:CmpSel,Search:None,FloatBorder:CmpBorder";
                border = "none";
              };
              documentation = {
                border = "single";
                #winhighlight = "Normal:CmpDoc,FloatBorder:CmpDocBorder";
              };
            };
            #view.entries = "native";
          };
        };

        # notification UI
        fidget = {
          enable = true;
          settings.notification = {
            override_vim_notify = true;
            #window.avoid = [ "NvimTree" ];
          };
        };

        # bottom statusline
        lualine = {
          enable = true;

          settings = {
            sections = {
              lualine_x = [
                "searchcount"
                "filetype"
              ];
            };

            options = {
              globalstatus = true;

              disabled_filetypes = [ "jrnl" ];

              sectionSeparators = {
                left = "";
                right = "";
              };
              componentSeparators = {
                left = "";
                right = "";
              };
            };
          };
        };
      };
    };
}
