;;; patsos-doom-modeline.el --- Mode-line -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(use-package doom-modeline
  :straight t
  :init
  (doom-modeline-mode)
  :custom
  (doom-modeline-icon t)
  (doom-modeline-major-mode-icon t)
  (doom-modeline-major-mode-color-icon t)
  (doom-modeline-minor-modes nil)

  (doom-modeline-hud nil)
  (doom-modeline-hud-width 2)
  (doom-modeline-height 16))

(use-package spacious-padding
  :straight t
  :config

  (setq spacious-padding-widths
		'( :internal-border-width 15
		   :header-line-width 4
		   :mode-line-width 6
		   :tab-width 4
		   :right-divider-width 30
		   :scroll-bar-width 8)))


(provide 'patsos-doom-modeline)
;;; patsos-doom-modeline.el ends here
