<?php
/**
 * SPDX-FileCopyrightText: 2026 Asociación Cultural Lebeche
 * SPDX-License-Identifier: AGPL-3.0-only
 *
 * Plantilla personalizada del modo mantenimiento de la nube Lebeche.
 * Sustituye a core/templates/update.user.php de Nextcloud (el core la usa en
 * maintenance mode vía lib/OC.php). Se despliega editando el fichero en
 * /volume1/stacks/nextcloud/html/core/templates/update.user.php (el html está
 * montado como volumen). OJO: una actualización de Nextcloud puede
 * sobrescribirla; re-aplicar después de cada upgrade.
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
