function [EEG, ica] = ICA(EEG, codigo)
% ICA  Corre ICA (Infomax estándar: runica con 'extended',0), clasifica los componentes con ICLabel y
% rechaza los componentes de artefacto. No guarda archivos: devuelve todo.
%
% Entradas:
%   EEG    : estructura de EEGLAB con el EEG filtrado (sin el canal de eventos)
%   codigo : arreglo de char que identifica a este EEG
% Salidas:
%   EEG : EEG con los componentes de artefacto eliminados
%   ica : estructura con la ICA antes (ica.antes) y después (ica.despues) de
%         remover los componentes, más la clasificación y los datos de contexto

assert(ischar(codigo) && ~isempty(codigo), 'codigo debe ser un arreglo de char no vacío');
semilla = 1;                                            % semilla para poder reproducir la descomposición

% EEG = pop_select(EEG, 'nochannel', {'EKG'}); % o el índice/nombre real del canal 22
dipfitPath = fileparts(which('pop_multifit'));
elcFile = fullfile(dipfitPath, 'standard_BEM', 'elec', 'standard_1020.elc');
EEG=pop_chanedit(EEG,'lookup',elcFile);
assert(all(~cellfun(@isempty,{EEG.chanlocs.theta})), 'Canales sin coordenadas');
%% ICA y clasificación
rng(semilla, 'twister');                                % se fija justo antes de runica (rndreset off); 'twister' evita el error del generador legacy
EEG = pop_runica(EEG, 'icatype', 'runica','rndreset','off','extended',0,'verbose','off');
EEG=pop_iclabel(EEG,'default'); %probabilidad de cada componente
categorias = {'Cerebro (Brain)', 'Músculo (Muscle)', 'Ojos (Eye)', 'Corazón (Heart)', 'Línea Eléctrica', 'Canal Malo', 'Ruido de Fondo'};
EEG=eeg_checkset(EEG,'ica');
nComp = size(EEG.icaweights,1);
for i = 1:nComp
    [porcentajeMax, indiceMax] = max(EEG.etc.ic_classification.ICLabel.classifications(i, :));
    fprintf('Componente %2d: %-20s (Probabilidad: %.1f%%)\n', i, categorias{indiceMax}, porcentajeMax * 100);
    EEG.componentes(i).id=i;
    EEG.componentes(i).categoria=categorias{indiceMax};
    EEG.componentes(i).porcentaje=porcentajeMax*100;
end
% %% gráficos de los componentes (con slider temporal)
% compPorFigura = 12;
% columnas = 3;
% filas = ceil(compPorFigura / columnas);
% nFiguras = ceil(nComp / compPorFigura);
% ventana = 10; % segundos a mostrar
% tMax = EEG.times(end)/1000; % EEG.times está en ms, lo pasamos a segundos
% for f = 1:nFiguras
%     hFig = figure('Name', sprintf('Componentes ICA (%d/%d)', f, nFiguras), ...
%            'NumberTitle', 'off', ...
%            'Units','normalized', 'OuterPosition',[0 0 1 0.92]); % dejamos margen abajo para el slider
%     inicio = (f-1)*compPorFigura + 1;
%     fin = min(f*compPorFigura, nComp);
%     ejes = gobjects(fin-inicio+1, 1); % guardamos los handles de los ejes de esta figura
%     for i = inicio:fin
%         [prob, idx] = max(EEG.etc.ic_classification.ICLabel.classifications(i,:));
%         posSubplot = i - inicio + 1;
%         ax = subplot(filas, columnas, posSubplot);
%         plot(ax, EEG.times/1000, EEG.icaact(i,:)); % tiempo en segundos
%         title(ax, sprintf('IC%d: %s (%.0f%%)', i, categorias{idx}, prob*100), 'FontSize', 8);
%         xlabel(ax, 'segundos');
%         xlim(ax, [0, ventana]); % ventana inicial: primeros 10 s
%         ejes(posSubplot) = ax;
%     end
%     % Slider para desplazar la ventana temporal en TODOS los subplots de esta figura
%     uicontrol('Parent', hFig, 'Style', 'slider', ...
%         'Units','normalized', 'Position',[0.15 0.02 0.7 0.03], ...
%         'Min', 0, 'Max', max(tMax - ventana, 0.001), 'Value', 0, ...
%         'Callback', @(src, ~) arrayfun(@(a) xlim(a, [src.Value, src.Value+ventana]), ejes));
% end
%% selección de componentes a rechazar
umbral = 0.8; % 80% de probabilidad
categoriasArtefacto = {'Músculo (Muscle)','Ojos (Eye)','Corazón (Heart)','Línea Eléctrica','Canal Malo'};
rechazar = [];
for i = 1:nComp
    [prob, idx] = max(EEG.etc.ic_classification.ICLabel.classifications(i,:));
    if ismember(categorias{idx}, categoriasArtefacto) && prob >= umbral
        rechazar(end+1) = i;
    end
end
%% estructura de salida: datos de contexto y ICA ANTES de remover componentes
ica = struct();
ica.codigo        = codigo;                          % código que identifica a este EEG
ica.setname       = EEG.setname;                     % nombre del EEG
ica.semilla       = semilla;                         % semilla usada con rng
ica.chanlocs      = EEG.chanlocs;                    % ubicaciones de los canales
ica.icachansind   = EEG.icachansind;                 % canales usados en la ICA
ica.clasificacion = EEG.etc.ic_classification.ICLabel.classifications;   % probabilidades de ICLabel
ica.rechazados    = rechazar;                        % componentes eliminados

ica.antes.icaweights = EEG.icaweights;               % pesos de separación [componentes x canales]
ica.antes.icasphere  = EEG.icasphere;                % matriz de blanqueo [canales x canales]
ica.antes.icawinv    = EEG.icawinv;                  % topografías (inversa de weights*sphere)
% las activaciones no se guardan: se recalculan como icaweights*icasphere*datos
%% remoción de componentes
if ~isempty(rechazar)                                   % pop_subcomp falla con una lista vacia
    EEG = pop_subcomp(EEG, rechazar, 0);
    EEG = eeg_checkset(EEG);
end
%% ICA DESPUÉS de remover componentes (lo que queda en EEG)
ica.despues.icaweights = EEG.icaweights;
ica.despues.icasphere  = EEG.icasphere;
ica.despues.icawinv    = EEG.icawinv;
end