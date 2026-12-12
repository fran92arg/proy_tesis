clear
clc
% NUEVO_EXCEL  arma una fila por cada registro procesado, con la columna det y las
% amplitudes y SNR de los cinco canales de interes, cada una en su columna.
% Columnas: amp_<f>Hz_r<k>_<canal>_<ventana> y snr_<f>Hz_r<k>_<canal>_<ventana>,
% donde <f> es la frecuencia de estimulacion y <k> la repeticion de esa
% frecuencia dentro del registro (r1 = primera vez que aparece).
rutaScripts = fileparts(mfilename('fullpath'));
raizProy    = fileparts(rutaScripts);
rutaResult  = fullfile(raizProy,'result');
load(fullfile(rutaResult,'objetos.mat'));              % variable obj, generada por main.m

%% codigos.txt: codigo del registro (Var1) y valor de det (Var3)
candidatos = {rutaScripts, raizProy, fullfile(raizProy,'data'), ...
              fullfile(raizProy,'resources'), rutaResult, pwd};
archivo_cod = '';
for k = 1:numel(candidatos)
    if isfile(fullfile(candidatos{k},'codigos.txt'))
        archivo_cod = fullfile(candidatos{k},'codigos.txt');
        break
    end
end
assert(~isempty(archivo_cod), 'No se encontro codigos.txt en: %s', strjoin(candidatos,', '));
M    = readtable(archivo_cod,'ReadVariableNames',false,'TextType','string');
cods = string(M.Var1);
dets = str2double(strrep(string(M.Var3),',','.'));      % acepta coma decimal

%% registros procesados (los objetos sin procesar se saltan)
validos = find(arrayfun(@(o) ~isempty(o.codigo) && height(o.tabla_eventos)>0, obj));
assert(~isempty(validos), 'No hay registros procesados en objetos.mat');
canales  = obj(validos(1)).canal;                       % {'P3','O1','P4','O2','Pz'}
ventanas = {'_02','_24','_46','_68','_810'};

%% frecuencias y repeticiones presentes, para tener las mismas columnas en todas las filas
frecs = [];
for i = validos
    frecs = [frecs; obj(i).tabla_eventos.frecuencia_Hz(:)];
end
frecs = unique(frecs(~isnan(frecs))).';
reps  = zeros(size(frecs));                             % maximo de repeticiones de cada frecuencia
for i = validos
    f = obj(i).tabla_eventos.frecuencia_Hz;
    for j = 1:numel(frecs)
        reps(j) = max(reps(j), sum(f==frecs(j)));
    end
end

%% nombres de columnas: primero todas las amp_, despues todas las snr_
tipos = {'amp','snr'};
nombres = {};
for t = 1:numel(tipos)
    for j = 1:numel(frecs)
        for r = 1:reps(j)
            for c = 1:numel(canales)
                for w = 1:numel(ventanas)
                    nombres{end+1} = sprintf('%s_%gHz_r%d_%s%s', tipos{t}, frecs(j), r, canales{c}, ventanas{w}); %#ok<SAGROW>
                end
            end
        end
    end
end
mapa = containers.Map(nombres, num2cell(1:numel(nombres)));

%% una fila por registro
n = numel(validos);
codigo    = strings(n,1);
valor_det = nan(n,1);
datos     = nan(n,numel(nombres));                      % NaN donde no hay dato
for q = 1:n
    o = obj(validos(q));
    tabla = o.tabla_eventos;
    codigo(q) = string(o.codigo);

    k = find(cods == codigo(q));
    if isempty(k)
        warning('Sin valor det en codigos.txt para %s (queda NaN).', codigo(q));
    else
        if numel(k) > 1
            warning('Codigo repetido en codigos.txt: %s (se usa el primero).', codigo(q));
        end
        valor_det(q) = dets(k(1));
    end

    for i = 1:height(tabla)
        f = tabla.frecuencia_Hz(i);
        if isnan(f), continue, end
        r = sum(tabla.frecuencia_Hz(1:i) == f);          % repeticion de esa frecuencia
        for c = 1:numel(canales)
            for w = 1:numel(ventanas)
                sufijo = sprintf('_%gHz_r%d_%s%s', f, r, canales{c}, ventanas{w});
                datos(q, mapa(['amp' sufijo])) = tabla.(['amp_' canales{c} ventanas{w}])(i);
                datos(q, mapa(['snr' sufijo])) = tabla.(['snr_' canales{c} ventanas{w}])(i);
            end
        end
    end
end

res = [table(codigo, valor_det, 'VariableNames', {'codigo','det'}), ...
       array2table(datos, 'VariableNames', nombres)];
writetable(res, fullfile(rutaResult,'resultados_cba1.xlsx'));
fprintf('Escrito %s: %d filas x %d columnas\n', fullfile(rutaResult,'resultados_cba1.xlsx'), height(res), width(res));
