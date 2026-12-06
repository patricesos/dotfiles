;;; patsos-wip.el --- Work in progress -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:


(defvar patsos-background-image
  "~/wallpaper/han-gain.jpg")

(defun patsos-set-background-image ()
  "Set a background image for the current frame."
  (interactive)
  (let ((image (expand-file-name patsos-background-image)))
	(when (file-exists-p image)
	  (set-frame-parameter nil 'alpha-background 100)
	  (set-face-background 'default "unspecified-bg"))))

;;(patsos-set-background-image)

(provide 'patsos-wip)
;;; patsos-wip.el ends here
