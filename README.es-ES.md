

# Repositorio de Scripts de MikroTik

Una colección completa de scripts y configuraciones de MikroTik RouterOS para diversos escenarios de redes. Este repositorio contiene scripts probados y documentados para configuraciones básicas, implementaciones de seguridad y soluciones de monitoreo.

## Estructura del Repositorio

```
mikrotik-scripts/
├── basic-configs/
│   ├── base-config.rsc          # Plantilla de configuración básica
│   ├── soho-config.rsc           # Configuración para oficina pequeña/domiciliaria
│   ├── enterprise-branch.rsc     # Configuración de sucursal empresarial
│   ├── isp-cpe.rsc              # Configuración de equipo en las instalaciones del cliente (CPE) para ISP
│   └── wisp-config.rsc          # Configuración de ISP inalámbrico
├── security/
│   ├── firewall-template.rsc   
│   ├── address-lists.rsc   
│   ├── layer7-filters.rsc
│   ├── vpn-configs.rsc   
│   └── auth-control.rsc       
├── monitoring/
│   ├── bandwidth-monitor.rsc
│   ├── backup-script.rsc
│   ├── log-management.rsc
│   └── health-check.rsc
```

## Instrucciones de Instalación

### Requisitos Previos
- Router MikroTik que ejecute RouterOS v7.x o posterior
- Acceso al router mediante Winbox o WebFig
- Conocimientos básicos de la configuración de RouterOS
- Acceso FTP/SSH (opcional)

### Instalación de Scripts

1. **Usando Winbox:**
   ```
   1. Descarga el archivo .rsc requerido
   2. Abre Winbox y conéctate a tu router
   3. Ve al menú Files
   4. Arrastra y suelta el archivo .rsc
   5. Terminal: /import file-name.rsc
   ```

2. **Usando WebFig:**
   ```
   1. Navega al menú Files
   2. Haz clic en el botón Upload
   3. Selecciona el archivo .rsc
   4. System -> Scripts -> Run Script
   ```

3. **Usando FTP:**
   ```
   1. Habilita el servicio FTP en el router
   2. Usa un cliente FTP para subir los scripts
   3. Conéctate mediante terminal
   4. Ejecuta: /import file-name.rsc
   ```

## Guías de Configuración

### Configuración Básica
1. Comienza con la plantilla base
2. Modifica las variables marcadas con <corchetes>
3. Ajusta las direcciones IP e interfaces
4. Importa la configuración
5. Verifica la conectividad

### Implementación de Seguridad
1. Comienza con las plantillas de firewall
2. Agrega listas de direcciones
3. Configura los filtros de Capa 7
4. Configura VPN si es necesario
5. Implementa la autenticación

### Configuración de Monitoreo
1. Configura la configuración de correo electrónico primero
2. Configura el monitoreo de ancho de banda
3. Implementa scripts de respaldo
4. Configura la gestión de registros
5. Habilita las verificaciones de estado

## Mejores Prácticas

### Generales
- Realiza siempre una copia de seguridad antes de realizar cambios
- Prueba las configuraciones en un entorno de laboratorio primero
- Documenta todas las modificaciones
- Utiliza contraseñas seguras
- Mantén RouterOS actualizado

### Seguridad
- Deshabilita los servicios no utilizados
- Cambia las contraseñas predeterminadas
- Usa listas de direcciones para el acceso de administración
- Implementa la generación de registros
- Realiza auditorías de seguridad regulares

### Monitoreo
- Configura notificaciones por correo electrónico
- Establece un horario regular de copias de seguridad
- Monitorea los recursos del sistema
- Mantén los registros organizados
- Prueba las alertas periódicamente

## Solución de Problemas Comunes

### Problemas de Configuración
```
Problema: La importación de la configuración falla
Solución: 
1. Verifica la compatibilidad con la versión de RouterOS
2. Comprueba la sintaxis en el archivo .rsc
3. Importa en modo seguro si es necesario
```

### Problemas de Conectividad
```
Problema: Sin internet después de la configuración
Soluciones:
1. Verifica la configuración de la puerta de enlace (gateway)
2. Revisa la configuración de DNS
3. Revisa las reglas del firewall
4. Confirma la configuración de NAT
```

### Problemas con VPN
```
Problema: El túnel VPN está caído
Soluciones:
1. Revisa las reglas del firewall
2. Verifica los certificados/claves
3. Confirma la asignación de direcciones IP
4. Revisa la configuración de enrutamiento
```

### Alertas de Monitoreo
```
Problema: No se reciben alertas
Soluciones:
1. Verifica la configuración de correo electrónico
2. Revisa la programación del script
3. Revisa las condiciones de activación
4. Confirma el acceso al servidor SMTP
```

## Personalización de Scripts

### Modificación de Scripts
1. Descarga el script original
2. Realiza una copia de seguridad
3. Edita los parámetros requeridos
4. Prueba en un entorno seguro
5. Documenta los cambios
6. Despliega el script modificado

### Variables a Modificar
- Direcciones IP
- Nombres de interfaces
- Configuración de correo electrónico
- Umbrales de monitoreo
- Ubicaciones de respaldo

## Soporte y Actualizaciones

- Revisa las actualizaciones de los scripts regularmente
- Consulta la documentación de MikroTik
- Prueba las nuevas características en un laboratorio
- Mantén un registro de cambios
- Reporta problemas a través del repositorio

## Cómo Contribuir

1. Haz un fork del repositorio
2. Crea una rama para la característica
3. Envía los cambios
4. Envía un pull request
5. Proporciona documentación

## Licencia

Este repositorio está bajo la licencia MIT - consulta el archivo LICENSE para más detalles.

## Agradecimientos

- Documentación de MikroTik
- Colaboradores de la comunidad
- Voluntarios de pruebas

## Contacto

Para soporte o preguntas, crea un issue en el repositorio o contacta a los mantenedores.

Recuerda reemplazar todos los valores de marcador de posición y probar exhaustivamente antes de su uso en producción.
