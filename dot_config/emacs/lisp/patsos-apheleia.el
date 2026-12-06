;;; patsos-apheleia.el --- Formatting -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(use-package apheleia
  :straight t
  :config
  (setf (alist-get 'python-mode    apheleia-mode-alist) '(ruff))
  (setf (alist-get 'python-ts-mode apheleia-mode-alist) '(ruff))
  (setf (alist-get 'c-mode         apheleia-mode-alist) '(clang-format))
  (setf (alist-get 'c++-mode       apheleia-mode-alist) '(clang-format))
  (setf (alist-get 'c-ts-mode      apheleia-mode-alist) '(clang-format))
  (setf (alist-get 'c++-ts-mode    apheleia-mode-alist) '(clang-format))

  (apheleia-global-mode 1))

(defun patsos-format-buffer ()
  "Format buffer."
  (interactive)
  (call-interactively #'apheleia-format-buffer))

(provide 'patsos-apheleia)
;;; patsos-apheleia.el ends here
