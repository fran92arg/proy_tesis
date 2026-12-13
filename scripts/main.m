clear
clc
close all
eeglab nogui;
% doble precision
pop_editoptions('option_single', 0);
%% rutas relativas del proyecto
rutaScripts   = fileparts(mfilename('fullpath')); % me da la ruta actual del script que ejecuto
raizProy = fileparts(rutaScripts); % subo un nivel de la carpeta que obtuve antes
rutaData     = fullfile(raizProy, 'data'); %Toma el valor que tenga la variable 

% raizProy y le agrega 'data' como subcarpeta, uniendo ambas partes con el separador 
% correcto (segun windows o linux)
%SOLO FUNCIONAN AL CORRER CON F5
%%

rutaResult  = fullfile(raizProy, 'result');
if ~isfolder(rutaResult), mkdir(rutaResult); end         % crea la carpeta si no existe
n_canales_esperados = 21;                                % canales EEG tras quitar el canal de eventos
datos = dir(fullfile(rutaData, '*.edf')); % con esto cargo los nombres de los .edf 
% en una estructura
cant_archivos=length(datos);
%%
rutafiltrados = fullfile(raizProy,'Filtrados');
if ~isfolder(rutafiltrados), mkdir(rutafiltrados); end   % crea la carpeta si no existe
archivo_ica = fullfile(rutafiltrados,'ica_todos.mat');
if isfile(archivo_ica), delete(archivo_ica); end     % solo al comienzo de main borro los datos ica pasados

%%
obj(cant_archivos)=pevocado;
eeg_preproc(cant_archivos)=datos_eeg;   % matriz completa [eventos x muestras x 21 canales]
%N=1;
%% Cargar los .edf
for i=1:cant_archivos
    obj(i).codigo=datos(i).name(1:end-4);
    % 'rmeventchan','on' quita el canal de eventos (canal 22) al cargar
    EEG = pop_biosig(fullfile(datos(i).folder, datos(i).name), 'rmeventchan','on');
    EEG=eeg_checkset(EEG);%verificar consistencia de la estructura
    fprintf('%s: %d canales tras cargar\n', obj(i).codigo, EEG.nbchan);
    assert(EEG.nbchan==n_canales_esperados, ...
        'Se esperaban %d canales EEG y hay %d: revisar que el canal de eventos se haya quitado.', n_canales_esperados, EEG.nbchan);
    %% butterworth pasaalto
    EEG=pasaalto(EEG);
    EEG=eeg_checkset(EEG);%verificar consistencia de la estructura
    %% butterworth Pasabajos
    EEG=pasabajo(EEG);
    EEG=eeg_checkset(EEG);%verificar consistencia de la estructura
    %% Filtro notch 50Hz
    EEG=notch(EEG);
    EEG=eeg_checkset(EEG);%verificar consistencia de la estructura
    %% ICA
    
    % agrega f_ antes del nombre al nuevo archivo (se escribe despues del ICA)
    nombre_salida = strcat('f_',datos(i).name);
    ruta_guarda_filtrado = fullfile(rutafiltrados, nombre_salida);
    [EEG, ica] = ICA(EEG,datos(i).name(1:end-4));
    eeg_preproc(i).ica = ica;                            % ICA tambien dentro del objeto
    campo = matlab.lang.makeValidName(ica.codigo);       % código válido como nombre de variable
%     campo = matlab.lang.makeValidName(ica.codigo);       % código válido como nombre de variable
%     if isfile(archivo_ica) && ismember(campo, who('-file', archivo_ica))
%         error('Ya existe una ICA guardada con el código "%s"; usá un código distinto.', campo);
%     end
    S = struct();
    S.(campo) = ica;
    % la primera vez el archivo no existe: se crea sin '-append'; después se agrega
    if isfile(archivo_ica)
        save(archivo_ica, '-struct', 'S', '-append');
    else
        save(archivo_ica, '-struct', 'S');
    end
    clear S
    % Guarda el EEG en formato EDF con pop_writeeeg. El analisis posterior (eventos,
    % espectros) usa el EEG en memoria y no este EDF: el EDF guarda enteros de 16 bits
    % y sus valores difieren levemente.
    try
        pop_writeeeg(EEG, ruta_guarda_filtrado, 'TYPE', 'EDF'); 
        fprintf('EEG filtrado guardado con éxito en: %s\n', ruta_guarda_filtrado);
    catch ME
        warning('Error al guardar EEG en %s: %s', ruta_guarda_filtrado, ME.message);
    end
    % guardamos la tabla de eventos limpia en el objeto
    obj(i).eventos(EEG);
    % segmentacion del eeg para exportar
    eeg_preproc(i).segmentar(EEG,obj(i).codigo,obj(i).tabla_eventos);
    obj(i).espectros(EEG);
    obj(i).snr();
end
%%
% savefile('objetos.mat');
save(fullfile(rutaResult,'objetos.mat'),"obj")
save(fullfile(rutaResult,'eeg_preproc.mat'),"eeg_preproc")
