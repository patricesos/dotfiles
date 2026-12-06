;;; patsos-compile.el --- Compile Configuration -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(use-package compile
  :ensure nil
  :defer t
  :custom
  (compilation-always-kill t)
  (ansi-color-for-compilation-mode t)
  (compilation-scroll-output 'first-error)
  :config
  ;; `ansi-color-for-compilation-mode' is only consulted by this filter, and
  ;; nothing installs it by default, so the setting above is inert without it.
  (add-hook 'compilation-filter-hook #'ansi-color-compilation-filter))



(use-package cmake-mode
  :straight t
  :mode ("CMakeLists\\.txt\\'" "\\.cmake\\'"))

(provide 'patsos-compile)
;;; patsos-compile.el ends here
