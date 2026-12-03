<?php
/**
 * SPDX-FileCopyrightText: 2026 Asociación Cultural Lebeche
 * SPDX-License-Identifier: AGPL-3.0-only
 *
 * Plantilla personalizada del modo mantenimiento de la nube Lebeche.
 *
 * Se instala como SOBREESCRITURA DE TEMA (no parchea el núcleo, así que
 * no rompe la verificación de integridad de Nextcloud):
 *   NAS: /volume1/stacks/nextcloud/html/themes/lebeche/core/templates/update.user.php
 *   Config: occ config:system:set theme --value=lebeche
 *
 * La carpeta /themes está excluida de la firma de código de Nextcloud
 * (lib/private/IntegrityCheck/Iterator/ExcludeFoldersByPathFilterIterator.php),
 * y las plantillas de core se buscan primero en themes/<tema>/core/templates/
 * (lib/private/Template/Template.php → getCoreTemplateDirs).
 *
 * OJO tras un upgrade de Nextcloud: si la plantilla original
 * core/templates/update.user.php cambia, revisar esta sobreescritura.
 */
?>
<div class="guest-box">
	<div class="icon-big icon-error"></div>
	<h2>Nube Lebeche en mantenimiento</h2>
	<p>Pelochi (Pelotxo) está haciendo tareas de mantenimiento en la nube de la asociación.
	Tus archivos, calendarios y carpetas están a salvo; esto solo tarda un rato.</p>
	<p>Si necesitas algo urgente, escríbenos a <strong>monderas@corrientelebeche.es</strong>.</p>
	<p>Esta página se recargará sola en cuanto la nube vuelva a estar disponible.</p>
	<script>setTimeout(function () { window.location.reload(); }, 30000);</script>
</div>
