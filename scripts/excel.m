clear
clc
load(fullfile(fileparts(fileparts(mfilename('fullpath'))),'result','objetos.mat'));
res=table();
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
    for j=1:height(tabla)
%     tabla=renamevars(tabla,'grupo','codigo');
    codigo(j,:)=obj(i).codigo;
    det(j,:)=obj(i).DC;
    end
    tabla=addvars(tabla,codigo,'before','grupo');
    tabla=addvars(tabla,det,'after','ind_frec');
    tabla=removevars(tabla,[2:6,8]);
    obj(i).tabla_eventos=tabla;
end
% 
for i=1:length(obj)
    if height(obj(i).tabla_eventos)==0, continue, end
    res=[res;obj(i).tabla_eventos];
end
% writetable(res,'resultados_cba1.xlsx');