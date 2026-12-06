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

(provide 'patsos-doom-modeline)
;;; patsos-doom-modeline.el ends here
