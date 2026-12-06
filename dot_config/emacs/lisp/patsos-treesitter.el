;;; patsos-treesiter.el --- Treesitter -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(use-package treesit-fold
  :straight t
  :demand t
  :commands (treesit-fold-close
			 treesit-fold-close-all
			 treesit-fold-open
			 treesit-fold-toggle
			 treesit-fold-open-all
			 treesit-fold-mode
			 global-treesit-fold-mode
			 treesit-fold-open-recursively
			 treesit-fold-line-comment-mode
			 global-treesit-fold-indicators-mode)

  :custom
  (treesit-fold-line-count-show t)
  ;; (treesit-fold-line-count-format " <glyph> %d ") ;; was a raw control char with no %d, so the line count never showed

  :config
  (set-face-attribute 'treesit-fold-replacement-face nil
					  :foreground "#808080"
					  :box nil
					  :weight 'bold)
  (global-treesit-fold-mode 1)
  :bind
  ;; Vanilla Emacs keybindings
  (("C-c z o" . 'treesit-fold-open)               ; Open fold at point
   ("C-c z O" . 'treesit-fold-open-recursively)   ; Open fold recursively
   ("C-c z r" . 'treesit-fold-open-all)           ; Open all folds
   ("C-c z c" . 'treesit-fold-close)              ; Close fold at point
   ("C-c z m" . 'treesit-fold-close-all)          ; Close all folds
   ("C-c z a" . 'treesit-fold-toggle))           ; Toggle fold at point
  )

(provide 'patsos-treesitter)
;;; patsos-treesitter.el ends here
