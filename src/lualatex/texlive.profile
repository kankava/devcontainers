# Profile for TeX Live's installer, install-tl (see `install-tl --help`). Only the
# infrastructure comes from the scheme: the packages are in packages.txt.
selected_scheme scheme-infraonly

TEXDIR /opt/texlive
TEXMFLOCAL /opt/texlive/texmf-local
TEXMFSYSCONFIG /opt/texlive/texmf-config
TEXMFSYSVAR /opt/texlive/texmf-var
TEXMFHOME ~/texmf
TEXMFCONFIG ~/.texlive/texmf-config
TEXMFVAR ~/.texlive/texmf-var

# No documentation or sources, which are most of TeX Live's size
tlpdbopt_install_docfiles 0
tlpdbopt_install_srcfiles 0
tlpdbopt_autobackup 0
tlpdbopt_create_formats 1
tlpdbopt_post_code 1
tlpdbopt_desktop_integration 0
tlpdbopt_file_assocs 0

# A4 paper, restricted \write18 (enough for minted), PATH set by the feature's containerEnv
instopt_letter 0
instopt_adjustpath 0
instopt_adjustrepo 1
instopt_portable 0
instopt_write18_restricted 1
