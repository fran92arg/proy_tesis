clear
clc
close all
eeglab nogui;
% doble precision
pop_editoptions('option_single', 0);
%% rutas relativas del proyecto
rutaScripts   = fileparts(mfilename('fullpath')); % me da la ruta actual del script que ejecuto
raizProy = fileparts(rutaScripts); % subo un nivel de la carpeta que obtuve antes
rutaData     = fullfile(raizProy, 'data'); %T oma el valor que tenga la variable 

% raizProy y le agrega 'data' como subcarpeta, uniendo ambas partes con el separador 
% correcto (segun windows o linux)
%SOLO FUNCIONAN AL CORRER CON F5
%%

rutaResult  = fullfile(raizProy, 'results');
eeglabRoot  = fullfile(raizProy, 'eeglab');
datos = dir(fullfile(rutaData, '*.edf')); % con esto cargo los nombres de los .edf 
% en una estructura
cant_archivos=length(datos);
codigos = {datos.name}.';
%%
rutafiltrados = fullfile(raizProy,'Filtrados');
if ~isfolder(rutafiltrados), mkdir(rutafiltrados); end   % crea la carpeta si no existe
archivo_ica = fullfile(rutafiltrados,'ica_todos.mat');
if isfile(archivo_ica), delete(archivo_ica); end     % solo al comienzo de main borro los datos ica pasados

%%
obj(cant_archivos)=pevocado;
%N=1;
%% Cargar los .edf
for i=1:cant_archivos
    obj(i).nombre=datos(i).name(1:end-4);
    % 'rmeventchan','on' quita el canal de eventos (canal 22) al cargar
    EEG = pop_biosig(fullfile(datos(i).folder, datos(i).name), 'rmeventchan','on');
    EEG=eeg_checkset(EEG);%verificar consistencia de la estructura
    f_muestreo=EEG.srate;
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
    
    % guardamos el eeg en el objeto para usar fft luego
    % obj(i).EEG=EEG.data;
    % agrega _f antes del nombre al nuevo archivo filtrado
    aux=strcat('f_',datos(i).name);
    rutafiltrados= fullfile(raizProy,'Filtrados');
    % outputFile = fullfile('C:\EEGData\Exports', 'my_exported_data.bdf');
    ruta_guarda_filtrado = fullfile(rutafiltrados, aux);
    [EEG, ica] = ICA(EEG,datos(i).name(1:end-4));
    nombre = matlab.lang.makeValidName(ica.codigo);      % código válido como nombre de variable
%     nombre = matlab.lang.makeValidName(ica.codigo);      % código válido como nombre de variable
%     if isfile(archivo_ica) && ismember(nombre, who('-file', archivo_ica))
%         error('Ya existe una ICA guardada con el código "%s"; usá un código distinto.', nombre);
%     end
    S = struct();
    S.(nombre) = ica;
    % la primera vez el archivo no existe: se crea sin '-append'; después se agrega
    if isfile(archivo_ica)
        save(archivo_ica, '-struct', 'S', '-append');
    else
        save(archivo_ica, '-struct', 'S');
    end
    clear S
    % Save EEG to BDF format using pop_writeeeg
    try
        pop_writeeeg(EEG, ruta_guarda_filtrado, 'TYPE', 'EDF'); 
        fprintf('EEG filtrado guardado con éxito en: %s\n', ruta_guarda_filtrado);
    catch ME
        fprintf('Error al guardar EEG: %s\n', ME.message);
    end
    % guardamos la tabla de eventos limpia en el objeto
    eventos(EEG,obj(i));
    espectros(EEG,obj(i));
    snr_total(obj(i));
end
%%
% savefile('objetos.mat');
save('objetos.mat',"obj")
