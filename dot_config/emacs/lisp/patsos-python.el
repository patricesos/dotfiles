;;; patsos-python.el --- Python configuration -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(setq python-indent-offset 4)

(defun patsos/pyp-mode ()
  "Major mode for Cinema 4D .pyp files: tree-sitter if its grammar is installed."
  (if (and (fboundp 'treesit-language-available-p)
           (treesit-language-available-p 'python))
      (python-ts-mode)
    (python-mode)))

(use-package python
  :ensure nil
  :mode
  ("\\.pyp\\'" . patsos/pyp-mode)
  :config
  (require 'eglot)
  (setq python-check-command "ruff check") ;; bare `ruff FILE' is rejected by current ruff
  (add-hook 'python-mode-hook 'eglot-ensure)
  (add-hook 'python-ts-mode-hook 'eglot-ensure)

  (add-to-list 'eglot-server-programs
			   '((python-ts-mode python-mode) . ("ty" "server"))))


(use-package pet
  :straight t
  :config
  (add-hook 'python-base-mode-hook 'pet-mode -10))

(provide 'patsos-python)
;;; patsos-python.el ends here
