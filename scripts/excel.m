clear
clc
load(fullfile(fileparts(fileparts(mfilename('fullpath'))),'result','objetos.mat'));
filas=[];
M = readtable('codigos.txt');


for i=1:length(obj)
    tabla=obj(i).tabla_eventos;
    if height(tabla)==0                          % objeto sin procesar: se salta
        warning('El objeto %d no tiene eventos (no se proceso); se omite.', i);
        continue
    end
%     cod;
    for k=1:height(M)
        % si codigo_obj==codigo del txt
        if obj(i).codigo==string(M.Var1(k))
            % asigno el valor de DCL a una columna nueva
            obj(i).DC=str2double(string(M.Var3(k)));
        end
    end
    if isempty(obj(i).DC)                        % codigo no encontrado en codigos.txt
        warning('Codigo "%s" no encontrado en codigos.txt; det = -1.', obj(i).codigo);
        obj(i).DC=-1;
    end
    filas(end+1)=i; %#ok<SAGROW>                 % objeto valido, se incluye en la salida
end

% Formato: una fila por archivo; columnas <f>Hz_amp_<canal><ventana> y <f>Hz_snr_..., promedio de las repeticiones de cada frecuencia
tabla1=obj(filas(1)).tabla_eventos;
vars=tabla1.Properties.VariableNames;
cols=[vars(startsWith(vars,'amp_')) vars(startsWith(vars,'snr_'))];   % amp (canal x ventana) y luego snr
nc=numel(cols);
frecs=[];
for i=filas
    frecs=[frecs; obj(i).tabla_eventos.frecuencia_Hz(:)]; %#ok<AGROW>
end
frecs=unique(frecs(~isnan(frecs))).';
nombres=cell(1,numel(frecs)*nc);
for jf=1:numel(frecs)
    for ic=1:nc
        nombres{(jf-1)*nc+ic}=sprintf('%gHz_%s',frecs(jf),cols{ic});
    end
end
datos=nan(numel(filas),numel(nombres));                 % NaN donde no hay dato
Codigo=strings(numel(filas),1);
det=nan(numel(filas),1);
for q=1:numel(filas)
    o=obj(filas(q));
    Codigo(q)=string(o.codigo);
    det(q)=o.DC;
    for jf=1:numel(frecs)
        idx=o.tabla_eventos.frecuencia_Hz==frecs(jf);
        if any(idx)
            for ic=1:nc
                datos(q,(jf-1)*nc+ic)=mean(o.tabla_eventos.(cols{ic})(idx),'omitnan');
            end
        end
    end
end
% se arma una celda (encabezado + datos) y se escribe con writecell/xlswrite, porque en esta version
% de MATLAB una tabla no admite nombres de variable que empiecen con un numero (8Hz_...)
[~,ord]=sort(Codigo);
salida=[{'Codigo','det'},nombres; cellstr(Codigo(ord)),num2cell(det(ord)),num2cell(datos(ord,:))];
if exist('writecell','file')
    writecell(salida,'resultados_cba.xlsx');
else
    xlswrite('resultados_cba.xlsx',salida);
end
