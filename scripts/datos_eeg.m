classdef datos_eeg<handle
   properties
       %nombres de los canales (etiquetas de EEG.chanlocs)
       canales cell = {};
       %codigo del paciente
       codigo char = '';
       frec_muestreo (1,1) double = 256;
       %duracion de cada segmento, en segundos
       duracion_s (1,1) double {mustBePositive} = 10;
       % eeg filtrado completo y reorganizado
       %tamaño: [n°de eventos x 2560 x n°canales] = [20 x 2560 x 21]
       seg_21canales double = [];
       %('VariableNames', {'grupo','muestra','tiempo_s','npulsos','etiqueta','frecuencia_Hz'});
       tabla_eventos table = table;
       %matrices de pesos del algoritmo ICA utilizado
       ica (1,1) struct = struct();
   end
   methods
       function segmentar(this,EEG,codigo,tabla)
           % SEGMENTAR  recibe el EEG filtrado y la tabla de eventos y guarda
           % la matriz completa [eventos x muestras x canales]: un segmento de
           % duracion_s segundos por evento, con TODOS los canales del EEG.
           % No modifica el objeto hasta que el calculo termino bien.
           fs = EEG.srate;
           n_muestras = round(this.duracion_s*fs);        % 10 s -> 2560 muestras a 256 Hz
           n_eventos  = height(tabla);                    % 20 eventos de estimulacion
           n_canales  = EEG.nbchan;                       % 21 canales EEG
           ini = tabla.muestra(:);
           assert(all(ini>=1) && all(ini+n_muestras-1<=size(EEG.data,2)), ...
               'Algun evento deja menos de %g s de registro.',this.duracion_s);
           seg = zeros(n_eventos,n_muestras,n_canales);
           for i = 1:n_eventos
               seg(i,:,:) = double(EEG.data(:,ini(i):ini(i)+n_muestras-1)).';
           end
           this.codigo        = codigo;
           this.canales       = {EEG.chanlocs.labels};
           this.frec_muestreo = fs;
           this.tabla_eventos = tabla;
           this.seg_21canales = seg;
       end
   end
end
