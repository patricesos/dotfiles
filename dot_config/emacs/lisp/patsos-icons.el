;;; patsos-icons.el --- Icon lookup for patsos config  -*- lexical-binding: t; -*-

;; Package-Requires: ((emacs "29.1") (nerd-icons "0.1"))

;;; Commentary:
;; Thin layer over nerd-icons.  Other patsos features (`ibuffer, `dired)
;; call these functions instead of nerd-icons directly, so overrides live
;; in one place.
;; One-time setup: M-x nerd-icons-install-fonts

;;; Code:

(defcustom patsos-icon-modules '(dired eshell ibuffer tab-bar)
  "List of Emacs Solo icon modules to enable.
Controls which modules display file type icons.

Valid values (combine in a list):
- \\='dired: Show file type icons in Dired buffers
- \\='eshell: Show file type icons in Eshell prompts
- \\='ibuffer: Show buffer type icons in Ibuffer
- \\='tab-bar: Show glyphs on tab and tab group names
- \\='nerd: Prefer Nerd Font glyphs over Emojis
- nil: Disable all icons

Default is \\='(DIRED ESHELL IBUFFER TAB-BAR), which uses Emoji icons.
Add \\='nerd to the list to use Nerd Font glyphs instead."
  :type '(set :tag "Emacs Solo icon modules"
			  (const :tag "Use icons on Dired" dired)
			  (const :tag "Use icons on Eshell" eshell)
			  (const :tag "Use icons on Ibuffer" ibuffer)
			  (const :tag "Use icons on Tab Bar" tab-bar)
			  (const :tag "Prefer Nerd Fonts icons over Emojis" nerd))
  :group 'patsos)

(defun patsos-icons-dired-mode-maybe ()
  "Enable `nerd-icons-dired-mode' when `dired' is in `patsos-icon-modules'."
  (when (memq 'dired patsos-icon-modules)
	(nerd-icons-dired-mode 1)))

(use-package nerd-icons-dired
  :straight t
  :hook
  (dired-mode . patsos-icons-dired-mode-maybe))

;; (use-package nerd-icons-ibuffer
;;   :straight t
;;   :straight t
;;   :hook
;;   (ibuffer-mode . nerd-icons-ibuffer-mode))

;; (setq ibuffer-formats
;;	  '((mark modified read-only locked " "
;;			  (icon 2 2 :left) " "
;;			  (name 30 30 :left :elide) " "
;;			  (size 9 -1 :right) " "
;;			  (mode 16 16 :left :elide) " "
;;			  filename-and-process)))

(require 'nerd-icons)

(defcustom patsos-icon-overrides
  '(("el"  . (nerd-icons-sucicon "nf-custom-emacs"))
	("org" . (nerd-icons-sucicon "nf-custom-orgmode")))
  "Extension -> (ICON-FUNCTION NAME), takes priority over nerd-icons."
  :type '(alist :key-type string :value-type sexp)
  :group 'patsos)

(defun patsos-icons-for-ext (ext)
  "Return the icon for file extension EXT (a string)."
  (let ((ext (downcase ext)))
	(if-let* ((o (assoc ext patsos-icon-overrides)))
		(apply (cadr o) (cddr o))
	  (nerd-icons-icon-for-extension ext))))

(defun patsos-icons-for-file (file)
  "Return the icon for FILE, a file name.
Honors `patsos-icon-overrides' (by extension) before falling back to nerd-icons."
  (let ((ext (file-name-extension file)))
	(if (and ext (assoc (downcase ext) patsos-icon-overrides))
		(patsos-icons-for-ext ext)
	  (nerd-icons-icon-for-file file))))

(defun patsos-icons-for-dir (dir)
  "Return the icon for directory DIR."
  (nerd-icons-icon-for-dir dir))

(defun patsos-icons-for-mode (mode)
  "Return the icon for major MODE, or a generic cog when unknown."
  (let ((icon (nerd-icons-icon-for-mode mode)))
	;; nerd-icons returns the mode symbol itself when nothing matches.
	(if (stringp icon)
		icon
	  (nerd-icons-faicon "nf-fa-cog"))))

(provide 'patsos-icons)
;;; patsos-icons.el ends here
