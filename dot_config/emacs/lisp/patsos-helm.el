;;; patsos-helm.el --- Helm toujours dans la fenêtre principale -*- lexical-binding: t; coding: utf-8; -*-

;;; Commentary:

;; Helm choisit lui-même dans quelle fenêtre poser son buffer, et ce choix est
;; hostile aux fenêtres latérales de patsos-filetree / patsos-outline /
;; patsos-sidebar.
;;
;; Le mécanisme, tel qu'il est dans `helm-display-buffer' :
;;
;;   1. `split-window-preferred-function' est liée à
;;      `helm-split-window-default-fn' pour toute la durée de l'affichage ;
;;   2. cette fonction *réutilise* une fenêtre existante dès qu'il y en a plus
;;      d'une : `(cl-case helm-split-window-default-side (below (or ...bis
;;      (selected-window))))' -- le dernier recours est la fenêtre sélectionnée,
;;      donc le panneau si le curseur y est ;
;;   3. `window--try-to-split-window' accepte n'importe quelle fenêtre vivante
;;      comme résultat, même quand ce n'est pas une nouvelle fenêtre ;
;;   4. `display-buffer-pop-up-window' appelle
;;      `(get-largest-window frame t)' : avec DEDICATED = t, les fenêtres
;;      latérales sont des candidates, malgré leur `(dedicated . t)'.
;;
;; Résultat : helm remplace le buffer du panneau, qui disparaît, et la liste de
;; candidats s'affiche dans 19 à 31 colonnes.  Ça se produit de façon
;; intermittente, selon la fenêtre sélectionnée et la présence d'un panneau.
;;
;; Remède retenu : remplacer `helm-display-function' par une fonction qui
;; ignore la fenêtre sélectionnée et découpe toujours la fenêtre *principale*.
;; Le panneau reste intact, et `helm-cleanup' défait la découpe au `C-g'.

;;; Code:

(require 'cl-lib)

(defun patsos-helm--main-window ()
  "Fenêtre principale du cadre courant : la plus grande fenêtre non latérale.
Les fenêtres créées par `display-buffer-in-side-window' (donc avec le paramètre
`window-side') sont écartées : helm ne doit jamais les occuper."
  (let ((candidates
		 (cl-remove-if (lambda (window) (window-parameter window 'window-side))
					   (window-list nil 'no-minibuf))))
	(or (car (sort candidates
				   (lambda (first second)
					 (> (* (window-total-width first) (window-total-height first))
						(* (window-total-width second) (window-total-height second))))))
		(selected-window))))

(defvar helm-display-function)
(declare-function helm-buffer-get "helm-core")

(defun patsos-helm-display-buffer (buffer &optional _resume)
  "Affiche le buffer helm BUFFER sous la fenêtre principale.
Remplace `helm-default-display-buffer' via `helm-display-function'.  BUFFER est
un nom de buffer, comme le passe `helm-display-buffer'."
  (let ((main-window (patsos-helm--main-window))
		(full-frame (and (get-buffer buffer)
						 (buffer-local-value 'helm-full-frame (get-buffer buffer)))))
	(if full-frame
		;; `helm-toggle-full-frame' : helm veut tout le cadre.  On lui donne la
		;; fenêtre principale entière, sans toucher aux panneaux (qu'on ne
		;; pourrait de toute façon pas supprimer, cf. `no-delete-other-windows').
		(progn
		  (set-window-buffer main-window buffer)
		  (delete-other-windows main-window))
	  ;; Cas normal : découper toujours la fenêtre principale, jamais le
	  ;; panneau.  Si le cadre est trop court pour une découpe, on réutilise la
	  ;; fenêtre principale plutôt que d'échouer.
	  (let ((helm-window
			 (or (and (> (window-height main-window) (* 2 window-min-height))
					  (split-window-no-error main-window nil 'below))
				 main-window)))
		(set-window-buffer helm-window buffer)
		(select-window helm-window)
		helm-window))))

(defun patsos-helm--install ()
  "Impose `patsos-helm-display-buffer' comme fonction d'affichage de helm."
  (setq helm-display-function #'patsos-helm-display-buffer))

(with-eval-after-load 'helm (patsos-helm--install))

(provide 'patsos-helm)
;;; patsos-helm.el ends here
