classdef pevocado<handle
   properties
       % etiquetas de los canales de interes (indices 4 5 13 14 21 del EEG)
       canal cell = {'P3','O1','P4','O2','Pz'};
       DC double = [];
       % codigo del registro (nombre del archivo sin extension)
       codigo char = '';
       % segmentos del eeg filtrado, solo los canales de interes
       % tamaño: [n°de eventos x 2560 x 5]
       seg_5canales double = [];
       %('VariableNames', {'grupo','muestra','tiempo_s','npulsos','etiqueta','frecuencia_Hz'});
       tabla_eventos table = table;
       % espectro de amplitud de cada ventana de 2 s, sin promediar
       % tamaño: [n°de eventos x 257 x n°de ventanas x n°de canales]
       matriz_tf double = [];
       % vector de frecuencias [Hz] de matriz_tf
       frec double = [];
   end
   methods
       function eventos(this,EEG)
           % EVENTOS  decodifica los grupos de pulsos del canal de eventos y
           % deja en this.tabla_eventos un evento de estimulacion por fila
           % (sin el evento de inicio). Uso: obj(i).eventos(EEG)
           %% --- 1. Parametros del usuario
           umbral_separacion_s      = 0.5;    % [s] separación máxima entre pulsos de un mismo grupo
                                              %     (reales ~195 ms; entre grupos hay >2 s)
           periodo_refractario_s    = 0.02;   % [s] dos eventos más cerca que esto = flancos del mismo pulso
           latencia_minima_muestras = 10;     % eventos antes de esta muestra = artefacto inicial del canal

           %% --- 2. Obtener los pulsos reales
           latencias_todas = round([EEG.event.latency]);

           % Descartar el artefacto inicial del canal (muestra 1)
           es_pulso_real = latencias_todas >= latencia_minima_muestras;

           latencia_eventos_muestras = sort(latencias_todas(es_pulso_real));
           tiempo_eventos_s = (latencia_eventos_muestras - 1) / EEG.srate;

           % Quedarse con un solo evento por pulso (descartar el segundo flanco)
           % es_segundo_flanco = [false, diff(tiempo_eventos_s) < periodo_refractario_s];
           cant_eventos      = numel(tiempo_eventos_s);
           es_segundo_flanco = false(1, cant_eventos);      % preasignado: nadie es duplicado por defecto

           for k = 2:cant_eventos                           % el evento 1 nunca puede ser duplicado
               separacion_s = tiempo_eventos_s(k) - tiempo_eventos_s(k-1);
               if separacion_s < periodo_refractario_s
                   es_segundo_flanco(k) = true;
               end
           end

           % tiempo_pulsos_s = tiempo_eventos_s(~es_segundo_flanco);
           tiempo_pulsos_s   = tiempo_eventos_s(~es_segundo_flanco);

           cant_pulsos = numel(tiempo_pulsos_s);
           fprintf('Eventos: %d -> pulsos: %d\n', numel(tiempo_eventos_s), cant_pulsos);
           %% --- 3. Agrupar pulsos (lazo for) ----------------------------------------
           cant_grupos            = 0;
           pulsos_por_grupo       = [];     % cantidad de pulsos de cada grupo
           t_primer_pulso_grupo_s = [];     % [s] instante del primer pulso de cada grupo
           t_ultimo_pulso_grupo_s = [];     % [s] instante del último pulso de cada grupo

           for k = 1:cant_pulsos
               % Un pulso abre un grupo nuevo si es el primero o si está lejos del anterior
               abre_grupo_nuevo = (k == 1) ||  (tiempo_pulsos_s(k) - tiempo_pulsos_s(k-1)) > umbral_separacion_s;

               if abre_grupo_nuevo
                   cant_grupos = cant_grupos + 1;
                   pulsos_por_grupo(cant_grupos)       = 1;
                   t_primer_pulso_grupo_s(cant_grupos) = tiempo_pulsos_s(k);
               else
                   pulsos_por_grupo(cant_grupos) = pulsos_por_grupo(cant_grupos) + 1;
               end

               % El último pulso se va actualizando hasta que cierra el grupo
               t_ultimo_pulso_grupo_s(cant_grupos) = tiempo_pulsos_s(k);
           end

           %% --- 4. Decodificar cada grupo (switch) ----------------------------------
           etiqueta_grupo      = repmat({'?'}, cant_grupos, 1);   % '?' = grupo no reconocido
           frecuencia_grupo_Hz = nan(cant_grupos, 1);             % NaN = sin frecuencia

           for g = 1:cant_grupos

               % El primer grupo debe ser el de inicio (1 pulso)
           %     if g == 1 && pulsos_por_grupo(g) ~= 1
           %         warning('El primer grupo tiene %d pulsos (se esperaba 1 = inicio).', pulsos_por_grupo(g));
           %     end

               switch pulsos_por_grupo(g)
                   case 1
                       if g == 1
                           etiqueta_grupo{g} = 'inicio';
                       else
                           warning('Grupo %d (t = %.2f s): 1 pulso fuera del inicio.', g, t_primer_pulso_grupo_s(g));
                       end
                   case 2
                       etiqueta_grupo{g}      = '8 Hz';
                       frecuencia_grupo_Hz(g) = 8;
                   case 3
                       etiqueta_grupo{g}      = '15 Hz';
                       frecuencia_grupo_Hz(g) = 15;
                   case 4
                       etiqueta_grupo{g}      = '23 Hz';
                       frecuencia_grupo_Hz(g) = 23;
                   case 5
                       etiqueta_grupo{g}      = '40 Hz';
                       frecuencia_grupo_Hz(g) = 40;
                   otherwise
                       warning('Grupo %d (t = %.2f s): %d pulsos, fuera de 1-5.', ...
                           g, t_primer_pulso_grupo_s(g), pulsos_por_grupo(g));
               end
           end

           %% --- 5. Un solo impulso por grupo, con su etiqueta de frecuencia
           % Criterio definido: el estimulo comienza en el primer pulso del grupo
           t_evento_grupo_s = t_primer_pulso_grupo_s;
           muestra_evento   = zeros(cant_grupos, 1);               % muestra donde cae cada grupo
           for g = 1:cant_grupos
               muestra_evento(g) = round(t_evento_grupo_s(g) * EEG.srate) + 1;    % tiempo -> n de muestra
           end

           % se modifica el objeto recien al final, cuando todo el calculo salio bien
           tabla = table((1:cant_grupos-1)', muestra_evento(2:end), t_evento_grupo_s(2:end)', ...
               pulsos_por_grupo(2:end)', etiqueta_grupo(2:end), frecuencia_grupo_Hz(2:end), ...
               'VariableNames', {'grupo','muestra','tiempo_s','npulsos','etiqueta','frecuencia_Hz'});
           this.tabla_eventos = tabla;
           disp(this.tabla_eventos);
       end

       function espectros(this,EEG)
           % ESPECTROS  recibe el eeg filtrado; usa this.tabla_eventos.
           % la tabla ya no incluye el evento de inicio: 20 eventos -> 20 filas
           % guarda el espectro de cada ventana de 2 s por separado (sin promediar)
           % Uso: obj(i).espectros(EEG)
           tabla = this.tabla_eventos;
           cant_eventos = height(tabla);             % 20 eventos de estimulacion
           duracion_ventana = 10*EEG.srate;         % 10 segundos -> 2560 muestras a 256 Hz
           canal_interes = [4 5 13 14 21];           % [P3 O1 P4 O2 Pz]
           cant_canales = length(canal_interes);

           %% segmentado: un evento por fila, 10 s por evento, un canal por página
           % matriz_EEG: [nEv x 2560 x nCh]
           matriz_EEG = zeros(cant_eventos,duracion_ventana,cant_canales);
           for k = 1:cant_canales
               for i = 1:cant_eventos
                   matriz_EEG(i,:,k) = EEG.data(canal_interes(k), tabla.muestra(i):tabla.muestra(i)+duracion_ventana-1);
               end
           end
           %% FFT de cada ventana de 2 s
           Fs = EEG.srate;
           N_puntos_2seg = 2*Fs;                                  % 512 muestras por ventana
           n_ventanas = floor(duracion_ventana/N_puntos_2seg);    % 5 ventanas por evento
           % Separar en ventanas: [nEv x N x nWin x nCh]
           Xw = reshape(matriz_EEG(:, 1:n_ventanas*N_puntos_2seg, :), cant_eventos, N_puntos_2seg, n_ventanas, cant_canales);
           Y  = fft(Xw, [], 2);                                   % FFT sobre la dimensión 2
           P2 = abs(Y/N_puntos_2seg);
           P1 = P2(:, 1:N_puntos_2seg/2+1, :, :);
           P1(:, 2:end-1, :, :) = 2*P1(:, 2:end-1, :, :);         % espectro unilateral
           f  = Fs*(0:(N_puntos_2seg/2))/N_puntos_2seg;           % 0 a Fs/2, paso 0.5 Hz

           % Espectro de cada ventana, sin promediar: [nEv x 257 x nWin x nCh]
           % matriz_fft(i,:,w,c) = espectro de amplitud del evento i, ventana w, canal c
           matriz_fft = P1;
           %% amplitud en la frecuencia de estimulación, por evento y por ventana
           fe = tabla.frecuencia_Hz;                              % frecuencia de estimulación de cada evento
           [~, indice] = min(abs(f(:).' - fe), [], 2);            % bin más cercano a cada frecuencia
           tabla.ind_frec = indice;
           etiquetas = this.canal;
           tiempo={'_02','_24','_46','_68','_810'};
           for k = 1:cant_canales
               valor = zeros(cant_eventos, n_ventanas);

               for i = 1:cant_eventos
                   valor(i,:) = squeeze(matriz_fft(i, indice(i), :, k)).';   % [1 x nWin]
           %         tabla.(['amp_' etiquetas{k} tiempo{k}]) = valor(i,k);
               end
               for w = 1:n_ventanas
                   tabla.(['amp_' etiquetas{k} tiempo{w}]) = valor(:,w);     % una columna por canal y ventana
               end
           end
           %% se modifica el objeto recien al final, cuando todo el calculo salio bien
           this.tabla_eventos = tabla;
           this.seg_5canales  = matriz_EEG;
           this.matriz_tf     = matriz_fft;
           this.frec          = f;
       end

       function snr(this)
           % SNR  relacion senal/ruido en la frecuencia de estimulacion, por
           % canal y ventana: amplitud / promedio de los 8 bins vecinos (+/- 2 Hz).
           % Requiere haber ejecutado eventos y espectros. Uso: obj(i).snr()
           etiquetas = {'snr_P3','snr_O1','snr_P4','snr_O2','snr_Pz'};
           tiempo={'_02','_24','_46','_68','_810'};
           cant_canales=length(etiquetas);
           cant_eventos=height(this.tabla_eventos);
           n_ventanas=length(tiempo);
           tabla = struct();
           for k = 1:cant_canales
               valor = zeros(cant_eventos, n_ventanas);
               for i = 1:cant_eventos
                   %sacamos el indice de la frecuencia de estimulacion
                   indice_amp=this.tabla_eventos.ind_frec(i);
                   %un vector con los indices a sumar +/- 2 Hz
                   indice_suma=indice_amp-4:indice_amp+4;
                   %vector con amplitudes de cada ventana
                   amp=squeeze(this.matriz_tf(i,indice_amp,:,k))';
                   acumulador=this.matriz_tf(i,indice_suma,:,k);
                   suma=squeeze(sum(acumulador))'; %sumatoria transpuesta, queda vector de 1x5
                   valor(i,:)=8*amp./(suma-amp);
               end
               for w = 1:n_ventanas
                   tabla.([etiquetas{k} tiempo{w}]) = valor(:,w);     % una columna por canal y ventana
               end
           end
           tabla_snr = struct2table(tabla);
           % se descartan columnas snr_ previas: asi el metodo se puede ejecutar mas de una vez
           base = this.tabla_eventos;
           base = base(:,~startsWith(base.Properties.VariableNames,'snr_'));
           this.tabla_eventos = [base tabla_snr];
       end
   end
end
