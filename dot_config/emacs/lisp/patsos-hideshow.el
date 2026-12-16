;;; patsos-hideshow.el --- Hideshow  -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(use-package hideshow
  :ensure nil
  :hook
  (prog-mode . hs-minor-mode)
  :config
  (setq hs-indicator-type 'margin) ;; margin fringe
  :custom
  (hs-show-indicators t)
  (hs-cycle-filter t)
  (hs-allow-nesting t)
  (hs-display-lines-hidden t)
  (hs-indentation-respect-end-block t)
  :custom-face
  (hs-ellipsis ((t (:inherit (shadow default)
							 :box (:line-width (1 . -1)
											   :color "#000000"
											   :style pressed-button)
							 :height 1)))))

(provide 'patsos-hideshow)
;;; patsos-hideshow.el ends here
