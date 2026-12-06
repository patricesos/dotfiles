;;; patsos-mingw.el --- MSYS2 / MinGW-w64 toolchain -*- lexical-binding: t; -*-
;;; Commentary:
;; Windows only.  Makes the MSYS2 MinGW-w64 toolchain usable from Emacs:
;;  - PATH and `exec-path': MinGW env first, then MSYS2 usr/bin
;;  - MSYSTEM, so MSYS2 tools pick the right environment
;;  - `M-x compile' (and grep) run through MSYS2 bash: make, &&, $(...) work
;;  - clangd gets --query-driver so it finds MinGW gcc's system headers
;;  - `M-x patsos/mingw-doctor' shows what Emacs actually finds, and what to
;;    `pacman -S' when something is missing
;; Load it AFTER patsos-emacs and patsos-eglot (it must win over both).
;;; Code:

(require 'cl-lib)
(require 'subr-x)

(defcustom patsos-msys2-root "F:/software/scoop/apps/msys2/current"
  "Root of the MSYS2 install."
  :type 'directory
  :group 'patsos)

(defcustom patsos-msys2-env "ucrt64"
  "MinGW environment to use: ucrt64, mingw64 or clang64."
  :type '(choice (const "ucrt64") (const "mingw64") (const "clang64"))
  :group 'patsos)

(defcustom patsos-msys2-bash-compile t
  "Non-nil: run `compile' and `grep' commands through MSYS2 bash."
  :type 'boolean
  :group 'patsos)

(defun patsos-msys2--dir (rel)
  "Absolute path of REL inside the MSYS2 root."
  (expand-file-name rel patsos-msys2-root))

(defun patsos-msys2--active-p ()
  "Non-nil when running on Windows with an MSYS2 install present."
  (and (eq system-type 'windows-nt)
	   (file-directory-p patsos-msys2-root)))

(defun patsos-msys2-setup ()
  "Put the MSYS2 toolchain at the front of PATH and `exec-path'.
Safe to call repeatedly: entries are moved to the front, never duplicated."
  (dolist (rel (list "usr/bin" (concat patsos-msys2-env "/bin")))
	(let ((dir (patsos-msys2--dir rel)))
	  (when (file-directory-p dir)
		(setq exec-path (cons dir (delete dir exec-path)))
		(let* ((win (convert-standard-filename dir))
			   (parts (split-string (or (getenv "PATH") "") path-separator t)))
		  (setenv "PATH" (mapconcat #'identity
									(cons win (delete win parts))
									path-separator))))))
  (setenv "MSYSTEM" (upcase patsos-msys2-env)))

;; ---------------------------------------------------------------- compile

(defun patsos-msys2--bash-for-compile (fn &rest args)
  "Around advice: run FN (`compilation-start') with MSYS2 bash as the shell."
  (let ((bash (patsos-msys2--dir "usr/bin/bash.exe")))
	(if (and patsos-msys2-bash-compile
			 (not (file-remote-p default-directory))
			 (file-executable-p bash))
		(let ((shell-file-name bash)
			  (shell-command-switch "-c"))
		  (apply fn args))
	  (apply fn args))))

;; ------------------------------------------------------------------ doctor

(defconst patsos-msys2--tools
  ;; (EXECUTABLE PREFIXED-P PACKAGE)
  '(("gcc" t "gcc") ("g++" t "gcc") ("make" nil "make") ("cmake" t "cmake")
	("ninja" t "ninja") ("gdb" t "gdb") ("clangd" t "clang-tools-extra")
	("clang-format" t "clang-tools-extra") ("pkg-config" t "pkgconf")
	("bash" nil "bash") ("find" nil "findutils") ("grep" nil "grep"))
  "Tools `patsos/mingw-doctor' looks for, and the pacman package of each.")

(defun patsos-msys2--prefix ()
  "pacman package prefix of the selected MinGW environment."
  (pcase patsos-msys2-env
	("mingw64" "mingw-w64-x86_64-")
	("clang64" "mingw-w64-clang-x86_64-")
	(_ "mingw-w64-ucrt-x86_64-")))

(defun patsos/mingw-doctor ()
  "Show which toolchain executables Emacs finds, and which are not MSYS2's."
  (interactive)
  (let ((root (file-name-as-directory (expand-file-name patsos-msys2-root)))
		(missing nil))
	(with-current-buffer (get-buffer-create "*mingw-doctor*")
	  (let ((inhibit-read-only t))
		(erase-buffer)
		(insert (format "MSYS2 root : %s\nenvironment: %s (MSYSTEM=%s)\n\n"
						patsos-msys2-root patsos-msys2-env (getenv "MSYSTEM")))
		(dolist (tool patsos-msys2--tools)
		  (let* ((exe (car tool))
				 (path (executable-find exe))
				 (ours (and path (string-prefix-p root (expand-file-name path)))))
			(insert (format "%-13s %s%s\n" exe (or path "-- NOT FOUND --")
							(cond ((null path) "")
								  (ours "")
								  (t "   <- NOT from MSYS2 (shadowing?)"))))
			(when (or (null path) (not ours))
			  (push tool missing))))
		(when missing
		  (insert "\nInstall in an \"MSYS2 UCRT64\" shell:\n  pacman -S --needed")
		  (dolist (tool (nreverse (cl-remove-duplicates
								   missing :key #'caddr :test #'equal :from-end t)))
			(insert " " (if (cadr tool) (patsos-msys2--prefix) "") (caddr tool)))
		  (insert "\n"))
		(goto-char (point-min))
		(special-mode)))
	(pop-to-buffer "*mingw-doctor*")))

;; ------------------------------------------------------------------- setup

(when (patsos-msys2--active-p)
  (patsos-msys2-setup)
  (advice-add 'compilation-start :around #'patsos-msys2--bash-for-compile)
  ;; Same flags as patsos-eglot.el plus --query-driver: without it clangd
  ;; cannot ask MinGW gcc for its system include paths and reports bogus
  ;; "file not found" errors on <stdio.h> & co.
  (with-eval-after-load 'eglot
	(add-to-list 'eglot-server-programs
				 `((c++-mode c++-ts-mode c-mode c-ts-mode)
				   . ("clangd" "--background-index" "--header-insertion=never"
					  ,(format "--query-driver=%s/*"
							   (patsos-msys2--dir
								(concat patsos-msys2-env "/bin"))))))))

(provide 'patsos-mingw)
;;; patsos-mingw.el ends here
