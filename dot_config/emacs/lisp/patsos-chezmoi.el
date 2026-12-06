;;; patsos-chezmoi.el --- Code Completion -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(use-package chezmoi
  :straight t)

;; (defun patsos-chezmoi-sync ()
;;   "Push the saved file into the chezmoi source state."
;;   (when (and buffer-file-name
;;			 (executable-find "chezmoi")
;;			 (string-match-p "\\.el\\'" buffer-file-name)
;;			 (string-prefix-p (expand-file-name user-emacs-directory)
;;							  buffer-file-name)
;;			 (not (string-match-p "/\\(straight\\|elpa\\|eln-cache\\)/"
;;								  buffer-file-name)))
;;	(start-process "chezmoi-add" "*chezmoi*" "chezmoi" "add" buffer-file-name)))

;; (add-hook 'after-save-hook #'patsos-chezmoi-sync)

(provide 'patsos-chezmoi)
;;; patsos-chezmoi.el ends here
