classdef datos_eeg<handle
   properties
       %nombres de canales
       canales=[]
       %codigo del paciente
       codigo=[];
       frec_muestreo=256;
       % eeg filtrado completo y reorganizado
       %tamaño: [n°de eventos x 2560 x n°canales]
       EEG;
       %('VariableNames', {'grupo','muestra','tiempo_s','npulsos','etiqueta','frecuencia_Hz'});
       tabla_eventos=table;
       %matrices de pesos del algoritmo ICA utilizado
       ica=struct();
   end
   methods

   end
end
