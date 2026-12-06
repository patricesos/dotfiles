;;; patsos-util.el --- Small shared helpers -*- lexical-binding: t; -*-
;;; Commentary:
;; Helpers used by more than one patsos module.
;;; Code:

(defun patsos/is-wsl ()
  "Return non-nil when Emacs runs inside WSL.
Looks at environment variables and /proc/version instead of spawning
`uname' (the old check ran a subprocess every time it was called)."
  (and (eq system-type 'gnu/linux)
       (or (getenv "WSL_DISTRO_NAME")
           (getenv "WSL_INTEROP")
           (and (file-readable-p "/proc/version")
                (with-temp-buffer
                  (insert-file-contents "/proc/version" nil 0 512)
                  (let ((case-fold-search t))
                    (re-search-forward "microsoft" nil t)))))
       t))

(provide 'patsos-util)
;;; patsos-util.el ends here
