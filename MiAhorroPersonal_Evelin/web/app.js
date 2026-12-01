'use strict';
const $ = id => document.getElementById(id);
const formato = new Intl.NumberFormat('es-MX', {style:'currency', currency:'MXN'});
const moneda = centavos => formato.format(centavos / 100);
let conectado = false;
let ocupado = false;
function fechaLocal() {
    const hoy = new Date();
    return `${hoy.getFullYear()}-${String(hoy.getMonth()+1).padStart(2,'0')}-${String(hoy.getDate()).padStart(2,'0')}`;
}
$('fecha').value = fechaLocal();
$('fecha').max = fechaLocal();
function botones() {
    document.querySelectorAll('button').forEach(b => b.disabled = !conectado || ocupado);
}
function conexion(ok) {
    conectado = ok;
    $('conexion').textContent = ok ? 'Conectado con Haskell' : 'Sin conexión con Haskell';
    $('conexion').className = 'conexion ' + (ok ? 'ok' : 'error');
    botones();
}
function aviso(texto, error = false) {
    $('aviso').hidden = false;
    $('aviso').textContent = texto;
    $('aviso').className = error ? 'error' : '';
}
async function solicitar(ruta, metodo = 'GET', datos) {
    const opciones = {method: metodo, cache: 'no-store'};
    if (datos !== undefined) {
        opciones.headers = {'Content-Type':'application/json'};
        opciones.body = JSON.stringify(datos);
    }
    let respuesta;
    try { respuesta = await fetch('/api' + ruta, opciones); }
    catch { conexion(false); throw new Error('No se pudo conectar con Haskell. Ejecuta el servidor y recarga esta página.'); }
    let resultado;
    try { resultado = await respuesta.json(); }
    catch { throw new Error('El servidor devolvió una respuesta no válida. Revisa la terminal.'); }
    if (!respuesta.ok) throw new Error(resultado.error || 'No se pudo completar la operación.');
    return resultado;
}
function centavos(input) {
    const valor = input.value.trim();
    if (!/^\d+(\.\d{1,2})?$/.test(valor)) throw new Error('Escribe una cantidad válida con máximo dos decimales.');
    const [pesos, decimales = ''] = valor.split('.');
    const n = Number(pesos)*100 + Number(decimales.padEnd(2,'0'));
    if (!Number.isSafeInteger(n) || n <= 0 || n > 100000000000) throw new Error('La cantidad está fuera del límite permitido.');
    return n;
}
function mostrar(d) {
    $('meta').value = d.meta ? (d.meta / 100).toFixed(2) : '';
    $('totalMeta').textContent = moneda(d.meta);
    $('totalAhorrado').textContent = moneda(d.total);
    $('restante').textContent = moneda(d.restante);
    $('barra').style.width = d.porcentaje + '%';
    $('progreso').setAttribute('aria-valuenow', d.porcentaje);
    $('porcentaje').textContent = d.porcentaje.toFixed(1) + '% completado';
    $('registros').textContent = d.aportaciones + (d.aportaciones === 1 ? ' aportación' : ' aportaciones');
    $('mensaje').textContent = d.mensaje;
    $('estimacion').textContent = !d.total ? 'Registra tus primeros ahorros para conocer el tiempo aproximado que te falta.' : !d.restante ? '¡Meta alcanzada! Ya conseguiste tu objetivo de ahorro.' : `Estimación de tu objetivo\nPromedio de ahorro semanal: ${moneda(d.promedioSemanal)}\nSemanas aproximadas restantes: ${d.semanasRestantes}\nEste cálculo es orientativo y no representa una cantidad semanal obligatoria.`;
    const tabla = $('historial');
    tabla.replaceChildren();
    if (!d.ahorros.length) {
        const celda = tabla.insertRow().insertCell();
        celda.colSpan = 4; celda.className = 'empty'; celda.textContent = 'Todavía no tienes ahorros registrados.';
    }
    for (const a of d.ahorros) {
        const fila = tabla.insertRow();
        for (const valor of [a.fecha, moneda(a.cantidad), a.motivo]) fila.insertCell().textContent = valor;
        const btn = document.createElement('button');
        btn.className = 'btn-delete'; btn.type = 'button'; btn.textContent = 'Eliminar';
        btn.addEventListener('click', () => eliminar(a.id));
        fila.insertCell().append(btn);
    }
    botones();
}
async function operacion(trabajo, exito) {
    if (ocupado || !conectado) return;
    ocupado = true; botones();
    try { mostrar(await trabajo()); aviso(exito); }
    catch (error) { aviso(error.message, true); }
    finally { ocupado = false; botones(); }
}
$('formMeta').addEventListener('submit', e => {
    e.preventDefault();
    operacion(() => solicitar('/meta','POST',{nuevaMeta:centavos($('meta'))}), '¡Tu meta de ahorro ha sido guardada!');
});
$('formAhorro').addEventListener('submit', e => {
    e.preventDefault();
    operacion(async () => {
        const d = await solicitar('/ahorros','POST',{monto:centavos($('cantidad')),dia:$('fecha').value,descripcion:$('motivo').value.trim()});
        $('cantidad').value = ''; $('motivo').value = '';
        return d;
    }, '¡Tu ahorro se registró correctamente!');
});
function eliminar(id) {
    if (confirm('¿Deseas eliminar este registro?')) operacion(() => solicitar('/ahorros/'+id,'DELETE'), 'El registro fue eliminado correctamente.');
}
(async () => {
    try { mostrar(await solicitar('/datos')); conexion(true); }
    catch (error) { conexion(false); aviso(error.message, true); }
})();
